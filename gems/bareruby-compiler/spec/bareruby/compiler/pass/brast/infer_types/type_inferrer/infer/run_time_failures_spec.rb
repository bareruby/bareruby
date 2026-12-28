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

    context "with calls whose receiver paths fail for a nil, a missing row or the arguments" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class NilClass
          def to_s = nil
          def add(other) = other
        end
        class Integer
          Primitive.native_def :add, function: :add, returns: Int, parameters: { self: Int, other: Int }
          def bar = 1
          def to_s(base) = base
          def bad = 2
        end
        class Exception
        end
        class StandardError < Exception
        end
        class NameError < StandardError
        end
        class NoMethodError < NameError
        end
        class ArgumentError < StandardError
        end
        class TypeError < StandardError
        end
        c = true
        y = c ? 1 : nil
        begin
          y.bar
          y.to_s(2)
          y.add(1.5)
        rescue => e
          e; nil
        end
        begin
          y&.bad(1)
        rescue => e
          e; nil
        end
        begin
          1.zap
          y.zap
        rescue => e
          e; nil
        end
      RUBY

      let(:nil_class) { statements.fetch(2) }
      let(:nil_class_scope) { children(nil_class, :body).fetch(0) }
      let(:to_s_method) { children(nil_class_scope, :body).fetch(0) }
      let(:to_s_method_scope) { children(to_s_method, :body).fetch(0) }
      let(:return_value) { children(to_s_method_scope, :variables).fetch(1) }
      let(:add_method) { children(nil_class_scope, :body).fetch(1) }
      let(:add_method_scope) { children(add_method, :body).fetch(0) }
      let(:return_value2) { children(add_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(add_method_scope, :variables).fetch(1) }
      let(:integer_class) { statements.fetch(3) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:add_method2) { children(integer_class_scope, :body).fetch(0) }
      let(:add_method2_scope) { children(add_method2, :body).fetch(0) }
      let(:return_value3) { children(add_method2_scope, :variables).fetch(2) }
      let(:other_definition2) { children(add_method2_scope, :variables).fetch(1) }
      let(:bar_method) { children(integer_class_scope, :body).fetch(1) }
      let(:bar_method_scope) { children(bar_method, :body).fetch(0) }
      let(:return_value4) { children(bar_method_scope, :variables).fetch(1) }
      let(:to_s_method2) { children(integer_class_scope, :body).fetch(2) }
      let(:to_s_method2_scope) { children(to_s_method2, :body).fetch(0) }
      let(:return_value5) { children(to_s_method2_scope, :variables).fetch(2) }
      let(:base_definition) { children(to_s_method2_scope, :variables).fetch(1) }
      let(:bad_method) { children(integer_class_scope, :body).fetch(3) }
      let(:bad_method_scope) { children(bad_method, :body).fetch(0) }
      let(:return_value6) { children(bad_method_scope, :variables).fetch(1) }
      let(:c_definition) { variable_definitions.fetch(1) }
      let(:y_definition) { variable_definitions.fetch(2) }
      let(:begin_node) { statements.fetch(12) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:e_definition) { children(rescue_node, :variables).fetch(0) }
      let(:rescue_node2) { children(begin_node, :rescue_clauses).fetch(1) }
      let(:e_definition2) { children(rescue_node2, :variables).fetch(0) }
      let(:rescue_node3) { children(begin_node, :rescue_clauses).fetch(2) }
      let(:e_definition3) { children(rescue_node3, :variables).fetch(0) }
      let(:begin_node2) { statements.fetch(13) }
      let(:rescue_node4) { children(begin_node2, :rescue_clauses).fetch(0) }
      let(:e_definition4) { children(rescue_node4, :variables).fetch(0) }
      let(:begin_node3) { statements.fetch(14) }
      let(:rescue_node5) { children(begin_node3, :rescue_clauses).fetch(0) }
      let(:e_definition5) { children(rescue_node5, :variables).fetch(0) }
      let(:exception_class) { statements.fetch(4) }
      let(:standard_error_class) { statements.fetch(5) }
      let(:name_error_class) { statements.fetch(6) }
      let(:no_method_error_class) { statements.fetch(7) }
      let(:argument_error_class) { statements.fetch(8) }
      let(:type_error_class) { statements.fetch(9) }
      let(:write_c) { statements.fetch(10) }
      let(:write_y) { statements.fetch(11) }
      let(:bar_call) { children(begin_node, :statements).fetch(0) }
      let(:to_s_call) { children(begin_node, :statements).fetch(1) }
      let(:add_call) { children(begin_node, :statements).fetch(2) }
      let(:bad_call) { children(begin_node2, :statements).fetch(0) }
      let(:constant_read_node) { children(nil_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(nil_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(to_s_method_scope, :variables).fetch(0) }
      let(:nil_node) { children(to_s_method_scope, :body).fetch(0) }
      let(:parameter_node) { children(add_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(add_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(add_method_scope, :body).fetch(0) }
      let(:constant_read_node2) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node4) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(add_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node5) { children(add_method2_scope, :variables).fetch(0) }
      let(:variable_definition_node6) { children(bar_method_scope, :variables).fetch(0) }
      let(:integer_node) { children(bar_method_scope, :body).fetch(0) }
      let(:parameter_node3) { children(to_s_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node7) { children(to_s_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(to_s_method2_scope, :body).fetch(0) }
      let(:variable_definition_node8) { children(bad_method_scope, :variables).fetch(0) }
      let(:integer_node2) { children(bad_method_scope, :body).fetch(0) }
      let(:constant_read_node3) { children(exception_class, :constant_path).fetch(0) }
      let(:scope_node) { children(exception_class, :body).fetch(0) }
      let(:variable_definition_node9) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node4) { children(standard_error_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(standard_error_class, :body).fetch(0) }
      let(:variable_definition_node10) { children(scope_node2, :variables).fetch(0) }
      let(:constant_read_node5) { children(name_error_class, :constant_path).fetch(0) }
      let(:scope_node3) { children(name_error_class, :body).fetch(0) }
      let(:variable_definition_node11) { children(scope_node3, :variables).fetch(0) }
      let(:constant_read_node6) { children(no_method_error_class, :constant_path).fetch(0) }
      let(:scope_node4) { children(no_method_error_class, :body).fetch(0) }
      let(:variable_definition_node12) { children(scope_node4, :variables).fetch(0) }
      let(:constant_read_node7) { children(argument_error_class, :constant_path).fetch(0) }
      let(:scope_node5) { children(argument_error_class, :body).fetch(0) }
      let(:variable_definition_node13) { children(scope_node5, :variables).fetch(0) }
      let(:constant_read_node8) { children(type_error_class, :constant_path).fetch(0) }
      let(:scope_node6) { children(type_error_class, :body).fetch(0) }
      let(:variable_definition_node14) { children(scope_node6, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_c, :target).fetch(0) }
      let(:true_kind_node) { children(write_c, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_y, :target).fetch(0) }
      let(:if_node) { children(write_y, :value).fetch(0) }
      let(:local_variable_read_node3) { children(if_node, :predicate).fetch(0) }
      let(:integer_node3) { children(if_node, :statements).fetch(0) }
      let(:nil_node2) { children(if_node, :subsequent).fetch(0) }
      let(:local_variable_read_node4) { children(bar_call, :receiver).fetch(0) }
      let(:local_variable_read_node5) { children(to_s_call, :receiver).fetch(0) }
      let(:argument_node) { children(to_s_call, :arguments).fetch(0) }
      let(:integer_node4) { children(argument_node, :value).fetch(0) }
      let(:local_variable_read_node6) { children(add_call, :receiver).fetch(0) }
      let(:argument_node2) { children(add_call, :arguments).fetch(0) }
      let(:float_node) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_read_node7) { children(rescue_node, :statements).fetch(0) }
      let(:nil_node3) { children(rescue_node, :statements).fetch(1) }
      let(:local_variable_read_node8) { children(rescue_node2, :statements).fetch(0) }
      let(:nil_node4) { children(rescue_node2, :statements).fetch(1) }
      let(:local_variable_read_node9) { children(rescue_node3, :statements).fetch(0) }
      let(:nil_node5) { children(rescue_node3, :statements).fetch(1) }
      let(:local_variable_read_node10) { children(rescue_node4, :statements).fetch(0) }
      let(:nil_node6) { children(rescue_node4, :statements).fetch(1) }
      let(:local_variable_read_node11) { children(bad_call, :receiver).fetch(0) }
      let(:argument_node3) { children(bad_call, :arguments).fetch(0) }
      let(:integer_node5) { children(argument_node3, :value).fetch(0) }
      let(:local_variable_read_node12) { children(rescue_node5, :statements).fetch(0) }
      let(:nil_node7) { children(rescue_node5, :statements).fetch(1) }
      let(:call_node) { children(begin_node3, :statements).fetch(0) }
      let(:integer_node6) { children(call_node, :receiver).fetch(0) }
      let(:call_node2) { children(begin_node3, :statements).fetch(1) }
      let(:local_variable_read_node13) { children(call_node2, :receiver).fetch(0) }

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
        expect(statements.drop(2).size).to eq(13)

        expect(nil_class[:kind]).to eq(:class)
        expect(nil_class[:line]).to eql(5)
        expect(nil_class[:fields].compact.size).to eq(1)
        expect(nil_class[:fields].fetch(:ancestors)).to eq(%i[NilClass Object BasicObject])
        expect(populated_blocks(nil_class).keys).to contain_exactly(:constant_path, :body)
        expect(nil_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(nil_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:NilClass)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(nil_class, :body).size).to eq(1)

        expect(nil_class_scope[:kind]).to eq(:scope)
        expect(nil_class_scope[:line]).to eql(5)
        expect(nil_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(nil_class_scope).keys).to contain_exactly(:variables, :body)
        expect(nil_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(nil_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:NilClass>")
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(children(nil_class_scope, :body).size).to eq(2)

        expect(to_s_method[:kind]).to eq(:method_definition)
        expect(to_s_method[:line]).to eql(6)
        expect(to_s_method[:fields].compact.size).to eq(4)
        expect(to_s_method[:fields].fetch(:name)).to eq(:to_s)
        expect(to_s_method[:fields].fetch(:kind)).to eq(:def)
        expect(to_s_method[:fields].fetch(:forwarding)).to be(false)
        expect(to_s_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(to_s_method).keys).to contain_exactly(:body)
        expect(to_s_method[:blocks][:body][:reachable]).to be_nil
        expect(children(to_s_method, :body).size).to eq(1)

        expect(to_s_method_scope[:kind]).to eq(:scope)
        expect(to_s_method_scope[:line]).to eql(6)
        expect(to_s_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(to_s_method_scope).keys).to contain_exactly(:variables, :body)
        expect(to_s_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(to_s_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(to_s_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(to_s_method_scope, :body).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(6)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(add_method[:kind]).to eq(:method_definition)
        expect(add_method[:line]).to eql(7)
        expect(add_method[:fields].compact.size).to eq(4)
        expect(add_method[:fields].fetch(:name)).to eq(:add)
        expect(add_method[:fields].fetch(:kind)).to eq(:def)
        expect(add_method[:fields].fetch(:forwarding)).to be(false)
        expect(add_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(add_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(add_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(add_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(7)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(add_method[:blocks][:body][:reachable]).to be_nil
        expect(children(add_method, :body).size).to eq(1)

        expect(add_method_scope[:kind]).to eq(:scope)
        expect(add_method_scope[:line]).to eql(7)
        expect(add_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(add_method_scope).keys).to contain_exactly(:variables, :body)
        expect(add_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(add_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(other_definition[:kind]).to eq(:variable_definition)
        expect(other_definition[:line]).to be_nil
        expect(other_definition[:fields].compact.size).to eq(2)
        expect(other_definition[:fields].fetch(:name)).to eq(:other)
        expect(other_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(other_definition)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value2)).to be_empty
        expect(add_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(add_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(7)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(integer_class[:kind]).to eq(:class)
        expect(integer_class[:line]).to eql(9)
        expect(integer_class[:fields].compact.size).to eq(1)
        expect(integer_class[:fields].fetch(:ancestors)).to eq(%i[Integer Object BasicObject])
        expect(populated_blocks(integer_class).keys).to contain_exactly(:constant_path, :body)
        expect(integer_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(integer_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(9)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Integer)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(integer_class, :body).size).to eq(1)

        expect(integer_class_scope[:kind]).to eq(:scope)
        expect(integer_class_scope[:line]).to eql(9)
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
        expect(children(integer_class_scope, :body).size).to eq(4)

        expect(add_method2[:kind]).to eq(:method_definition)
        expect(add_method2[:line]).to eql(10)
        expect(add_method2[:fields].compact.size).to eq(5)
        expect(add_method2[:fields].fetch(:name)).to eq(:add)
        expect(add_method2[:fields].fetch(:kind)).to eq(:native_def)
        expect(add_method2[:fields].fetch(:function)).to eq(:add)
        expect(add_method2[:fields].fetch(:forwarding)).to be(false)
        expect(add_method2[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(add_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(add_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(add_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(10)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(add_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(add_method2, :body).size).to eq(1)

        expect(add_method2_scope[:kind]).to eq(:scope)
        expect(add_method2_scope[:line]).to eql(10)
        expect(add_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(add_method2_scope).keys).to contain_exactly(:variables)
        expect(add_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(add_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(other_definition2[:kind]).to eq(:variable_definition)
        expect(other_definition2[:line]).to be_nil
        expect(other_definition2[:fields].compact.size).to eq(2)
        expect(other_definition2[:fields].fetch(:name)).to eq(:other)
        expect(other_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(other_definition2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty

        expect(bar_method[:kind]).to eq(:method_definition)
        expect(bar_method[:line]).to eql(11)
        expect(bar_method[:fields].compact.size).to eq(4)
        expect(bar_method[:fields].fetch(:name)).to eq(:bar)
        expect(bar_method[:fields].fetch(:kind)).to eq(:def)
        expect(bar_method[:fields].fetch(:forwarding)).to be(false)
        expect(bar_method[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(bar_method).keys).to contain_exactly(:body)
        expect(bar_method[:blocks][:body][:reachable]).to be_nil
        expect(children(bar_method, :body).size).to eq(1)

        expect(bar_method_scope[:kind]).to eq(:scope)
        expect(bar_method_scope[:line]).to eql(11)
        expect(bar_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(bar_method_scope).keys).to contain_exactly(:variables, :body)
        expect(bar_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(bar_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value4)).to be_empty
        expect(bar_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(bar_method_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(11)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(to_s_method2[:kind]).to eq(:method_definition)
        expect(to_s_method2[:line]).to eql(12)
        expect(to_s_method2[:fields].compact.size).to eq(4)
        expect(to_s_method2[:fields].fetch(:name)).to eq(:to_s)
        expect(to_s_method2[:fields].fetch(:kind)).to eq(:def)
        expect(to_s_method2[:fields].fetch(:forwarding)).to be(false)
        expect(to_s_method2[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(to_s_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(to_s_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(to_s_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(12)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(base_definition.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(to_s_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(to_s_method2, :body).size).to eq(1)

        expect(to_s_method2_scope[:kind]).to eq(:scope)
        expect(to_s_method2_scope[:line]).to eql(12)
        expect(to_s_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(to_s_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(to_s_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(to_s_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(base_definition[:kind]).to eq(:variable_definition)
        expect(base_definition[:line]).to be_nil
        expect(base_definition[:fields].compact.size).to eq(2)
        expect(base_definition[:fields].fetch(:name)).to eq(:base)
        expect(base_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(base_definition)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value5)).to be_empty
        expect(to_s_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(to_s_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(12)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(base_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(bad_method[:kind]).to eq(:method_definition)
        expect(bad_method[:line]).to eql(13)
        expect(bad_method[:fields].compact.size).to eq(4)
        expect(bad_method[:fields].fetch(:name)).to eq(:bad)
        expect(bad_method[:fields].fetch(:kind)).to eq(:def)
        expect(bad_method[:fields].fetch(:forwarding)).to be(false)
        expect(bad_method[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(bad_method).keys).to contain_exactly(:body)
        expect(bad_method[:blocks][:body][:reachable]).to be_nil
        expect(children(bad_method, :body).size).to eq(1)

        expect(bad_method_scope[:kind]).to eq(:scope)
        expect(bad_method_scope[:line]).to eql(13)
        expect(bad_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(bad_method_scope).keys).to contain_exactly(:variables, :body)
        expect(bad_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(bad_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(1)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node8)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact).to be_empty
        expect(populated_blocks(return_value6)).to be_empty
        expect(bad_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(bad_method_scope, :body).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(13)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(exception_class[:kind]).to eq(:class)
        expect(exception_class[:line]).to eql(15)
        expect(exception_class[:fields].compact.size).to eq(2)
        expect(exception_class[:fields].fetch(:type)).to eq(:nil)
        expect(exception_class[:fields].fetch(:ancestors)).to eq(%i[Exception Object BasicObject])
        expect(populated_blocks(exception_class).keys).to contain_exactly(:constant_path, :body)
        expect(exception_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(exception_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(15)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:Exception)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(exception_class[:blocks][:body][:reachable]).to be_nil
        expect(children(exception_class, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(15)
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
        expect(standard_error_class[:line]).to eql(17)
        expect(standard_error_class[:fields].compact.size).to eq(2)
        expect(standard_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(standard_error_class[:fields].fetch(:ancestors)).to eq(%i[StandardError Exception Object BasicObject])
        expect(populated_blocks(standard_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(standard_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(standard_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(17)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:StandardError)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(standard_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(standard_error_class, :body).size).to eq(1)

        expect(scope_node2[:kind]).to eq(:scope)
        expect(scope_node2[:line]).to eql(17)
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

        expect(name_error_class[:kind]).to eq(:class)
        expect(name_error_class[:line]).to eql(19)
        expect(name_error_class[:fields].compact.size).to eq(2)
        expect(name_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(name_error_class[:fields].fetch(:ancestors)).to eq(%i[NameError StandardError Exception Object
                                                                     BasicObject])
        expect(populated_blocks(name_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(name_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(name_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(19)
        expect(constant_read_node5[:fields].compact.size).to eq(2)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:NameError)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node5)).to be_empty
        expect(name_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(name_error_class, :body).size).to eq(1)

        expect(scope_node3[:kind]).to eq(:scope)
        expect(scope_node3[:line]).to eql(19)
        expect(scope_node3[:fields].compact).to be_empty
        expect(populated_blocks(scope_node3).keys).to contain_exactly(:variables)
        expect(scope_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node3, :variables).size).to eq(1)

        expect(variable_definition_node11[:kind]).to eq(:variable_definition)
        expect(variable_definition_node11[:line]).to be_nil
        expect(variable_definition_node11[:fields].compact.size).to eq(2)
        expect(variable_definition_node11[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node11[:fields].fetch(:type)).to eq(:"#<Class:NameError>")
        expect(populated_blocks(variable_definition_node11)).to be_empty

        expect(no_method_error_class[:kind]).to eq(:class)
        expect(no_method_error_class[:line]).to eql(21)
        expect(no_method_error_class[:fields].compact.size).to eq(2)
        expect(no_method_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(no_method_error_class[:fields].fetch(:ancestors)).to eq(%i[NoMethodError NameError StandardError
                                                                          Exception Object BasicObject])
        expect(populated_blocks(no_method_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(no_method_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(no_method_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(21)
        expect(constant_read_node6[:fields].compact.size).to eq(2)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:NoMethodError)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node6)).to be_empty
        expect(no_method_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(no_method_error_class, :body).size).to eq(1)

        expect(scope_node4[:kind]).to eq(:scope)
        expect(scope_node4[:line]).to eql(21)
        expect(scope_node4[:fields].compact).to be_empty
        expect(populated_blocks(scope_node4).keys).to contain_exactly(:variables)
        expect(scope_node4[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node4, :variables).size).to eq(1)

        expect(variable_definition_node12[:kind]).to eq(:variable_definition)
        expect(variable_definition_node12[:line]).to be_nil
        expect(variable_definition_node12[:fields].compact.size).to eq(2)
        expect(variable_definition_node12[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node12[:fields].fetch(:type)).to eq(:"#<Class:NoMethodError>")
        expect(populated_blocks(variable_definition_node12)).to be_empty

        expect(argument_error_class[:kind]).to eq(:class)
        expect(argument_error_class[:line]).to eql(23)
        expect(argument_error_class[:fields].compact.size).to eq(2)
        expect(argument_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(argument_error_class[:fields].fetch(:ancestors)).to eq(%i[ArgumentError StandardError Exception Object
                                                                         BasicObject])
        expect(populated_blocks(argument_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(argument_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(argument_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node7[:kind]).to eq(:constant_read)
        expect(constant_read_node7[:line]).to eql(23)
        expect(constant_read_node7[:fields].compact.size).to eq(2)
        expect(constant_read_node7[:fields].fetch(:name)).to eq(:ArgumentError)
        expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node7)).to be_empty
        expect(argument_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(argument_error_class, :body).size).to eq(1)

        expect(scope_node5[:kind]).to eq(:scope)
        expect(scope_node5[:line]).to eql(23)
        expect(scope_node5[:fields].compact).to be_empty
        expect(populated_blocks(scope_node5).keys).to contain_exactly(:variables)
        expect(scope_node5[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node5, :variables).size).to eq(1)

        expect(variable_definition_node13[:kind]).to eq(:variable_definition)
        expect(variable_definition_node13[:line]).to be_nil
        expect(variable_definition_node13[:fields].compact.size).to eq(2)
        expect(variable_definition_node13[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node13[:fields].fetch(:type)).to eq(:"#<Class:ArgumentError>")
        expect(populated_blocks(variable_definition_node13)).to be_empty

        expect(type_error_class[:kind]).to eq(:class)
        expect(type_error_class[:line]).to eql(25)
        expect(type_error_class[:fields].compact.size).to eq(2)
        expect(type_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(type_error_class[:fields].fetch(:ancestors)).to eq(%i[TypeError StandardError Exception Object
                                                                     BasicObject])
        expect(populated_blocks(type_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(type_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(type_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node8[:kind]).to eq(:constant_read)
        expect(constant_read_node8[:line]).to eql(25)
        expect(constant_read_node8[:fields].compact.size).to eq(2)
        expect(constant_read_node8[:fields].fetch(:name)).to eq(:TypeError)
        expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node8)).to be_empty
        expect(type_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(type_error_class, :body).size).to eq(1)

        expect(scope_node6[:kind]).to eq(:scope)
        expect(scope_node6[:line]).to eql(25)
        expect(scope_node6[:fields].compact).to be_empty
        expect(populated_blocks(scope_node6).keys).to contain_exactly(:variables)
        expect(scope_node6[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node6, :variables).size).to eq(1)

        expect(variable_definition_node14[:kind]).to eq(:variable_definition)
        expect(variable_definition_node14[:line]).to be_nil
        expect(variable_definition_node14[:fields].compact.size).to eq(2)
        expect(variable_definition_node14[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node14[:fields].fetch(:type)).to eq(:"#<Class:TypeError>")
        expect(populated_blocks(variable_definition_node14)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(27)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(27)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(27)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_y[:kind]).to eq(:write)
        expect(write_y[:line]).to eql(28)
        expect(write_y[:fields].compact).to be_empty
        expect(populated_blocks(write_y).keys).to contain_exactly(:target, :value)
        expect(write_y[:blocks][:target][:reachable]).to be_nil
        expect(children(write_y, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(28)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_y[:blocks][:value][:reachable]).to be_nil
        expect(children(write_y, :value).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(28)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(28)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(28)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(28)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(29)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(children(begin_node, :statements).size).to eq(3)

        expect(bar_call[:kind]).to eq(:call)
        expect(bar_call[:line]).to eql(30)
        expect(bar_call[:fields].compact.size).to eq(7)
        expect(bar_call[:fields].fetch(:nil_failure_class)).to eq(:NoMethodError)
        expect(bar_call[:fields].fetch(:name)).to eq(:bar)
        expect(bar_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(bar_call[:fields].fetch(:forwarding)).to be(false)
        expect(bar_call[:fields].fetch(:attribute_write)).to be(false)
        expect(bar_call[:fields].fetch(:callee)).to eql(bar_method.fetch(:id))
        expect(bar_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(bar_call).keys).to contain_exactly(:receiver, :failures)
        expect(bar_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(bar_call, :receiver).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(30)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(to_s_call[:kind]).to eq(:call)
        expect(to_s_call[:line]).to eql(31)
        expect(to_s_call[:fields].compact.size).to eq(8)
        expect(to_s_call[:fields].fetch(:nil_failure_class)).to eq(:ArgumentError)
        expect(to_s_call[:fields].fetch(:name)).to eq(:to_s)
        expect(to_s_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(to_s_call[:fields].fetch(:forwarding)).to be(false)
        expect(to_s_call[:fields].fetch(:attribute_write)).to be(false)
        expect(to_s_call[:fields].fetch(:callee)).to eql(to_s_method2.fetch(:id))
        expect(to_s_call[:fields].fetch(:nil_callee)).to eql(to_s_method.fetch(:id))
        expect(to_s_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(to_s_call).keys).to contain_exactly(:receiver, :arguments, :failures)
        expect(to_s_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(to_s_call, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(31)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(to_s_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(to_s_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(31)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(base_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(31)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(add_call[:kind]).to eq(:call)
        expect(add_call[:line]).to eql(32)
        expect(add_call[:fields].compact.size).to eq(7)
        expect(add_call[:fields].fetch(:failure_class)).to eq(:TypeError)
        expect(add_call[:fields].fetch(:name)).to eq(:add)
        expect(add_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(add_call[:fields].fetch(:forwarding)).to be(false)
        expect(add_call[:fields].fetch(:attribute_write)).to be(false)
        expect(add_call[:fields].fetch(:nil_callee)).to eql(add_method.fetch(:id))
        expect(add_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(add_call).keys).to contain_exactly(:receiver, :arguments, :failures)
        expect(add_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(add_call, :receiver).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(32)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(add_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(add_call, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(32)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(32)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty
        expect(children(begin_node, :rescue_clauses).size).to eq(3)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(33)
        expect(rescue_node[:fields].compact.size).to eq(2)
        expect(rescue_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(rescue_node[:fields].fetch(:exception_class)).to eq(:NoMethodError)
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node, :variables).size).to eq(1)

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:NoMethodError)
        expect(populated_blocks(e_definition)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node, :statements).size).to eq(2)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(34)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:NoMethodError)
        expect(populated_blocks(local_variable_read_node7)).to be_empty

        expect(nil_node3[:kind]).to eq(:nil)
        expect(nil_node3[:line]).to eql(34)
        expect(nil_node3[:fields].compact).to be_empty
        expect(populated_blocks(nil_node3)).to be_empty

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(33)
        expect(rescue_node2[:fields].compact.size).to eq(2)
        expect(rescue_node2[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(rescue_node2[:fields].fetch(:exception_class)).to eq(:ArgumentError)
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node2[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node2, :variables).size).to eq(1)

        expect(e_definition2[:kind]).to eq(:variable_definition)
        expect(e_definition2[:line]).to be_nil
        expect(e_definition2[:fields].compact.size).to eq(2)
        expect(e_definition2[:fields].fetch(:name)).to eq(:e)
        expect(e_definition2[:fields].fetch(:type)).to eq(:ArgumentError)
        expect(populated_blocks(e_definition2)).to be_empty
        expect(rescue_node2[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node2, :statements).size).to eq(2)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(34)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:ArgumentError)
        expect(populated_blocks(local_variable_read_node8)).to be_empty

        expect(nil_node4[:kind]).to eq(:nil)
        expect(nil_node4[:line]).to eql(34)
        expect(nil_node4[:fields].compact).to be_empty
        expect(populated_blocks(nil_node4)).to be_empty

        expect(rescue_node3[:kind]).to eq(:rescue)
        expect(rescue_node3[:line]).to eql(33)
        expect(rescue_node3[:fields].compact.size).to eq(2)
        expect(rescue_node3[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(rescue_node3[:fields].fetch(:exception_class)).to eq(:TypeError)
        expect(populated_blocks(rescue_node3).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node3[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node3, :variables).size).to eq(1)

        expect(e_definition3[:kind]).to eq(:variable_definition)
        expect(e_definition3[:line]).to be_nil
        expect(e_definition3[:fields].compact.size).to eq(2)
        expect(e_definition3[:fields].fetch(:name)).to eq(:e)
        expect(e_definition3[:fields].fetch(:type)).to eq(:TypeError)
        expect(populated_blocks(e_definition3)).to be_empty
        expect(rescue_node3[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node3, :statements).size).to eq(2)

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(34)
        expect(local_variable_read_node9[:fields].compact.size).to eq(2)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(local_variable_read_node9[:fields].fetch(:type)).to eq(:TypeError)
        expect(populated_blocks(local_variable_read_node9)).to be_empty

        expect(nil_node5[:kind]).to eq(:nil)
        expect(nil_node5[:line]).to eql(34)
        expect(nil_node5[:fields].compact).to be_empty
        expect(populated_blocks(nil_node5)).to be_empty

        expect(begin_node2[:kind]).to eq(:begin)
        expect(begin_node2[:line]).to eql(36)
        expect(begin_node2[:fields].compact.size).to eq(1)
        expect(begin_node2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(begin_node2).keys).to contain_exactly(:rescue_clauses, :statements)
        expect(begin_node2[:blocks][:rescue_clauses][:reachable]).to be_nil
        expect(children(begin_node2, :rescue_clauses).size).to eq(1)

        expect(rescue_node4[:kind]).to eq(:rescue)
        expect(rescue_node4[:line]).to eql(38)
        expect(rescue_node4[:fields].compact.size).to eq(2)
        expect(rescue_node4[:fields].fetch(:variable)).to eql(e_definition4.fetch(:id))
        expect(rescue_node4[:fields].fetch(:exception_class)).to eq(:ArgumentError)
        expect(populated_blocks(rescue_node4).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node4[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node4[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node4, :variables).size).to eq(1)

        expect(e_definition4[:kind]).to eq(:variable_definition)
        expect(e_definition4[:line]).to be_nil
        expect(e_definition4[:fields].compact.size).to eq(2)
        expect(e_definition4[:fields].fetch(:name)).to eq(:e)
        expect(e_definition4[:fields].fetch(:type)).to eq(:ArgumentError)
        expect(populated_blocks(e_definition4)).to be_empty
        expect(rescue_node4[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node4, :statements).size).to eq(2)

        expect(local_variable_read_node10[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node10[:line]).to eql(39)
        expect(local_variable_read_node10[:fields].compact.size).to eq(2)
        expect(local_variable_read_node10[:fields].fetch(:variable)).to eql(e_definition4.fetch(:id))
        expect(local_variable_read_node10[:fields].fetch(:type)).to eq(:ArgumentError)
        expect(populated_blocks(local_variable_read_node10)).to be_empty

        expect(nil_node6[:kind]).to eq(:nil)
        expect(nil_node6[:line]).to eql(39)
        expect(nil_node6[:fields].compact).to be_empty
        expect(populated_blocks(nil_node6)).to be_empty
        expect(children(begin_node2, :statements).size).to eq(1)

        expect(bad_call[:kind]).to eq(:call)
        expect(bad_call[:line]).to eql(37)
        expect(bad_call[:fields].compact.size).to eq(7)
        expect(bad_call[:fields].fetch(:failure_class)).to eq(:ArgumentError)
        expect(bad_call[:fields].fetch(:name)).to eq(:bad)
        expect(bad_call[:fields].fetch(:safe_navigation)).to be(true)
        expect(bad_call[:fields].fetch(:forwarding)).to be(false)
        expect(bad_call[:fields].fetch(:attribute_write)).to be(false)
        expect(bad_call[:fields].fetch(:callee)).to eql(bad_method.fetch(:id))
        expect(bad_call[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(bad_call).keys).to contain_exactly(:receiver, :arguments, :failures)
        expect(bad_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(bad_call, :receiver).size).to eq(1)

        expect(local_variable_read_node11[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node11[:line]).to eql(37)
        expect(local_variable_read_node11[:fields].compact.size).to eq(2)
        expect(local_variable_read_node11[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(local_variable_read_node11[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node11)).to be_empty
        expect(bad_call[:blocks][:arguments][:reachable]).to be(true)
        expect(children(bad_call, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(37)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(37)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(begin_node3[:kind]).to eq(:begin)
        expect(begin_node3[:line]).to eql(41)
        expect(begin_node3[:fields].compact).to be_empty
        expect(populated_blocks(begin_node3).keys).to contain_exactly(:rescue_clauses, :statements)
        expect(begin_node3[:blocks][:rescue_clauses][:reachable]).to be_nil
        expect(children(begin_node3, :rescue_clauses).size).to eq(1)

        expect(rescue_node5[:kind]).to eq(:rescue)
        expect(rescue_node5[:line]).to eql(44)
        expect(rescue_node5[:fields].compact.size).to eq(1)
        expect(rescue_node5[:fields].fetch(:variable)).to eql(e_definition5.fetch(:id))
        expect(populated_blocks(rescue_node5).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node5[:blocks][:exceptions][:reachable]).to be(false)
        expect(rescue_node5[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node5, :variables).size).to eq(1)

        expect(e_definition5[:kind]).to eq(:variable_definition)
        expect(e_definition5[:line]).to be_nil
        expect(e_definition5[:fields].compact.size).to eq(2)
        expect(e_definition5[:fields].fetch(:name)).to eq(:e)
        expect(e_definition5[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(e_definition5)).to be_empty
        expect(rescue_node5[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node5, :statements).size).to eq(2)

        expect(local_variable_read_node12[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node12[:line]).to eql(45)
        expect(local_variable_read_node12[:fields].compact.size).to eq(2)
        expect(local_variable_read_node12[:fields].fetch(:variable)).to eql(e_definition5.fetch(:id))
        expect(local_variable_read_node12[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node12)).to be_empty

        expect(nil_node7[:kind]).to eq(:nil)
        expect(nil_node7[:line]).to eql(45)
        expect(nil_node7[:fields].compact).to be_empty
        expect(populated_blocks(nil_node7)).to be_empty
        expect(children(begin_node3, :statements).size).to eq(2)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(42)
        expect(call_node[:fields].compact.size).to eq(5)
        expect(call_node[:fields].fetch(:failure_class)).to eq(:NoMethodError)
        expect(call_node[:fields].fetch(:name)).to eq(:zap)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(42)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node6)).to be_empty

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(43)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:failure_class)).to eq(:NoMethodError)
        expect(call_node2[:fields].fetch(:nil_failure_class)).to eq(:NoMethodError)
        expect(call_node2[:fields].fetch(:name)).to eq(:zap)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(local_variable_read_node13[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node13[:line]).to eql(43)
        expect(local_variable_read_node13[:fields].compact.size).to eq(2)
        expect(local_variable_read_node13[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(local_variable_read_node13[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node13)).to be_empty
      end
    end

    context "with interpolations whose to_s raises, is missing on the value or is missing on every way" do
      let(:source) { <<~'RUBY' }
        class BasicObject
          def initialize; end
        end
        class Object < BasicObject
        end
        class NilClass
          def to_s = Primitive.raise_exception(Bar)
        end
        class Exception
        end
        class StandardError < Exception
        end
        class Bar < StandardError
        end
        class NameError < StandardError
        end
        class NoMethodError < NameError
        end
        c = true
        y = c ? 1 : nil
        begin
          "#{y}"
        rescue => e
          e; nil
        end
        begin
          "#{2}"
        rescue => e
          e; nil
        end
      RUBY

      let(:basic_object_class) { statements.fetch(0) }
      let(:basic_object_class_scope) { children(basic_object_class, :body).fetch(0) }
      let(:initialize_method) { children(basic_object_class_scope, :body).fetch(0) }
      let(:initialize_method_scope) { children(initialize_method, :body).fetch(0) }
      let(:return_value) { children(initialize_method_scope, :variables).fetch(1) }
      let(:nil_class) { statements.fetch(2) }
      let(:nil_class_scope) { children(nil_class, :body).fetch(0) }
      let(:to_s_method) { children(nil_class_scope, :body).fetch(0) }
      let(:to_s_method_scope) { children(to_s_method, :body).fetch(0) }
      let(:return_value2) { children(to_s_method_scope, :variables).fetch(1) }
      let(:c_definition) { variable_definitions.fetch(1) }
      let(:y_definition) { variable_definitions.fetch(2) }
      let(:begin_node) { statements.fetch(10) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:e_definition) { children(rescue_node, :variables).fetch(0) }
      let(:rescue_node2) { children(begin_node, :rescue_clauses).fetch(1) }
      let(:e_definition2) { children(rescue_node2, :variables).fetch(0) }
      let(:begin_node2) { statements.fetch(11) }
      let(:rescue_node3) { children(begin_node2, :rescue_clauses).fetch(0) }
      let(:e_definition3) { children(rescue_node3, :variables).fetch(0) }
      let(:object_class) { statements.fetch(1) }
      let(:exception_class) { statements.fetch(3) }
      let(:standard_error_class) { statements.fetch(4) }
      let(:bar_class) { statements.fetch(5) }
      let(:name_error_class) { statements.fetch(6) }
      let(:no_method_error_class) { statements.fetch(7) }
      let(:write_c) { statements.fetch(8) }
      let(:write_y) { statements.fetch(9) }
      let(:constant_read_node) { children(basic_object_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(basic_object_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(initialize_method_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(object_class, :constant_path).fetch(0) }
      let(:scope_node) { children(object_class, :body).fetch(0) }
      let(:variable_definition_node3) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node3) { children(nil_class, :constant_path).fetch(0) }
      let(:variable_definition_node4) { children(nil_class_scope, :variables).fetch(0) }
      let(:variable_definition_node5) { children(to_s_method_scope, :variables).fetch(0) }
      let(:raise_exception_node) { children(to_s_method_scope, :body).fetch(0) }
      let(:argument_node) { children(raise_exception_node, :arguments).fetch(0) }
      let(:constant_read_node4) { children(argument_node, :value).fetch(0) }
      let(:constant_read_node5) { children(exception_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(exception_class, :body).fetch(0) }
      let(:variable_definition_node6) { children(scope_node2, :variables).fetch(0) }
      let(:constant_read_node6) { children(standard_error_class, :constant_path).fetch(0) }
      let(:scope_node3) { children(standard_error_class, :body).fetch(0) }
      let(:variable_definition_node7) { children(scope_node3, :variables).fetch(0) }
      let(:constant_read_node7) { children(bar_class, :constant_path).fetch(0) }
      let(:scope_node4) { children(bar_class, :body).fetch(0) }
      let(:variable_definition_node8) { children(scope_node4, :variables).fetch(0) }
      let(:constant_read_node8) { children(name_error_class, :constant_path).fetch(0) }
      let(:scope_node5) { children(name_error_class, :body).fetch(0) }
      let(:variable_definition_node9) { children(scope_node5, :variables).fetch(0) }
      let(:constant_read_node9) { children(no_method_error_class, :constant_path).fetch(0) }
      let(:scope_node6) { children(no_method_error_class, :body).fetch(0) }
      let(:variable_definition_node10) { children(scope_node6, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_c, :target).fetch(0) }
      let(:true_kind_node) { children(write_c, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_y, :target).fetch(0) }
      let(:if_node) { children(write_y, :value).fetch(0) }
      let(:local_variable_read_node) { children(if_node, :predicate).fetch(0) }
      let(:integer_node) { children(if_node, :statements).fetch(0) }
      let(:nil_node) { children(if_node, :subsequent).fetch(0) }
      let(:interpolated_string_node) { children(begin_node, :statements).fetch(0) }
      let(:embedded_statements_node) { children(interpolated_string_node, :parts).fetch(0) }
      let(:local_variable_read_node2) { children(embedded_statements_node, :body).fetch(0) }
      let(:local_variable_read_node3) { children(rescue_node, :statements).fetch(0) }
      let(:nil_node2) { children(rescue_node, :statements).fetch(1) }
      let(:local_variable_read_node4) { children(rescue_node2, :statements).fetch(0) }
      let(:nil_node3) { children(rescue_node2, :statements).fetch(1) }
      let(:interpolated_string_node2) { children(begin_node2, :statements).fetch(0) }
      let(:embedded_statements_node2) { children(interpolated_string_node2, :parts).fetch(0) }
      let(:integer_node2) { children(embedded_statements_node2, :body).fetch(0) }
      let(:local_variable_read_node5) { children(rescue_node3, :statements).fetch(0) }
      let(:nil_node4) { children(rescue_node3, :statements).fetch(1) }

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

        expect(nil_class[:kind]).to eq(:class)
        expect(nil_class[:line]).to eql(6)
        expect(nil_class[:fields].compact.size).to eq(1)
        expect(nil_class[:fields].fetch(:ancestors)).to eq(%i[NilClass Object BasicObject])
        expect(populated_blocks(nil_class).keys).to contain_exactly(:constant_path, :body)
        expect(nil_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(nil_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(6)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:NilClass)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(children(nil_class, :body).size).to eq(1)

        expect(nil_class_scope[:kind]).to eq(:scope)
        expect(nil_class_scope[:line]).to eql(6)
        expect(nil_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(nil_class_scope).keys).to contain_exactly(:variables, :body)
        expect(nil_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(nil_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:NilClass>")
        expect(populated_blocks(variable_definition_node4)).to be_empty
        expect(children(nil_class_scope, :body).size).to eq(1)

        expect(to_s_method[:kind]).to eq(:method_definition)
        expect(to_s_method[:line]).to eql(7)
        expect(to_s_method[:fields].compact.size).to eq(4)
        expect(to_s_method[:fields].fetch(:name)).to eq(:to_s)
        expect(to_s_method[:fields].fetch(:kind)).to eq(:def)
        expect(to_s_method[:fields].fetch(:forwarding)).to be(false)
        expect(to_s_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(to_s_method).keys).to contain_exactly(:body)
        expect(children(to_s_method, :body).size).to eq(1)

        expect(to_s_method_scope[:kind]).to eq(:scope)
        expect(to_s_method_scope[:line]).to eql(7)
        expect(to_s_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(to_s_method_scope).keys).to contain_exactly(:variables, :body)
        expect(to_s_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(to_s_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value2)).to be_empty
        expect(to_s_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(to_s_method_scope, :body).size).to eq(1)

        expect(raise_exception_node[:kind]).to eq(:raise_exception)
        expect(raise_exception_node[:line]).to eql(7)
        expect(raise_exception_node[:fields].compact.size).to eq(3)
        expect(raise_exception_node[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node[:fields].fetch(:exception_class)).to eq(:Bar)
        expect(raise_exception_node[:fields].fetch(:callee)).to eql(initialize_method.fetch(:id))
        expect(populated_blocks(raise_exception_node).keys).to contain_exactly(:arguments)
        expect(raise_exception_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(7)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(7)
        expect(constant_read_node4[:fields].compact.size).to eq(4)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:Bar)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node4[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
        expect(constant_read_node4[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node4)).to be_empty

        expect(exception_class[:kind]).to eq(:class)
        expect(exception_class[:line]).to eql(9)
        expect(exception_class[:fields].compact.size).to eq(2)
        expect(exception_class[:fields].fetch(:type)).to eq(:nil)
        expect(exception_class[:fields].fetch(:ancestors)).to eq(%i[Exception Object BasicObject])
        expect(populated_blocks(exception_class).keys).to contain_exactly(:constant_path, :body)
        expect(exception_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(exception_class, :constant_path).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(9)
        expect(constant_read_node5[:fields].compact.size).to eq(2)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:Exception)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node5)).to be_empty
        expect(exception_class[:blocks][:body][:reachable]).to be_nil
        expect(children(exception_class, :body).size).to eq(1)

        expect(scope_node2[:kind]).to eq(:scope)
        expect(scope_node2[:line]).to eql(9)
        expect(scope_node2[:fields].compact).to be_empty
        expect(populated_blocks(scope_node2).keys).to contain_exactly(:variables)
        expect(scope_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node2, :variables).size).to eq(1)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:Exception>")
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(standard_error_class[:kind]).to eq(:class)
        expect(standard_error_class[:line]).to eql(11)
        expect(standard_error_class[:fields].compact.size).to eq(2)
        expect(standard_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(standard_error_class[:fields].fetch(:ancestors)).to eq(%i[StandardError Exception Object BasicObject])
        expect(populated_blocks(standard_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(standard_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(standard_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(11)
        expect(constant_read_node6[:fields].compact.size).to eq(2)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:StandardError)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node6)).to be_empty
        expect(standard_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(standard_error_class, :body).size).to eq(1)

        expect(scope_node3[:kind]).to eq(:scope)
        expect(scope_node3[:line]).to eql(11)
        expect(scope_node3[:fields].compact).to be_empty
        expect(populated_blocks(scope_node3).keys).to contain_exactly(:variables)
        expect(scope_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node3, :variables).size).to eq(1)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"#<Class:StandardError>")
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(bar_class[:kind]).to eq(:class)
        expect(bar_class[:line]).to eql(13)
        expect(bar_class[:fields].compact.size).to eq(2)
        expect(bar_class[:fields].fetch(:type)).to eq(:nil)
        expect(bar_class[:fields].fetch(:ancestors)).to eq(%i[Bar StandardError Exception Object BasicObject])
        expect(populated_blocks(bar_class).keys).to contain_exactly(:constant_path, :body)
        expect(bar_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(bar_class, :constant_path).size).to eq(1)

        expect(constant_read_node7[:kind]).to eq(:constant_read)
        expect(constant_read_node7[:line]).to eql(13)
        expect(constant_read_node7[:fields].compact.size).to eq(2)
        expect(constant_read_node7[:fields].fetch(:name)).to eq(:Bar)
        expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node7)).to be_empty
        expect(bar_class[:blocks][:body][:reachable]).to be_nil
        expect(children(bar_class, :body).size).to eq(1)

        expect(scope_node4[:kind]).to eq(:scope)
        expect(scope_node4[:line]).to eql(13)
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

        expect(name_error_class[:kind]).to eq(:class)
        expect(name_error_class[:line]).to eql(15)
        expect(name_error_class[:fields].compact.size).to eq(2)
        expect(name_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(name_error_class[:fields].fetch(:ancestors)).to eq(%i[NameError StandardError Exception Object
                                                                     BasicObject])
        expect(populated_blocks(name_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(name_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(name_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node8[:kind]).to eq(:constant_read)
        expect(constant_read_node8[:line]).to eql(15)
        expect(constant_read_node8[:fields].compact.size).to eq(2)
        expect(constant_read_node8[:fields].fetch(:name)).to eq(:NameError)
        expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node8)).to be_empty
        expect(name_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(name_error_class, :body).size).to eq(1)

        expect(scope_node5[:kind]).to eq(:scope)
        expect(scope_node5[:line]).to eql(15)
        expect(scope_node5[:fields].compact).to be_empty
        expect(populated_blocks(scope_node5).keys).to contain_exactly(:variables)
        expect(scope_node5[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node5, :variables).size).to eq(1)

        expect(variable_definition_node9[:kind]).to eq(:variable_definition)
        expect(variable_definition_node9[:line]).to be_nil
        expect(variable_definition_node9[:fields].compact.size).to eq(2)
        expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node9[:fields].fetch(:type)).to eq(:"#<Class:NameError>")
        expect(populated_blocks(variable_definition_node9)).to be_empty

        expect(no_method_error_class[:kind]).to eq(:class)
        expect(no_method_error_class[:line]).to eql(17)
        expect(no_method_error_class[:fields].compact.size).to eq(2)
        expect(no_method_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(no_method_error_class[:fields].fetch(:ancestors)).to eq(%i[NoMethodError NameError StandardError
                                                                          Exception Object BasicObject])
        expect(populated_blocks(no_method_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(no_method_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(no_method_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node9[:kind]).to eq(:constant_read)
        expect(constant_read_node9[:line]).to eql(17)
        expect(constant_read_node9[:fields].compact.size).to eq(2)
        expect(constant_read_node9[:fields].fetch(:name)).to eq(:NoMethodError)
        expect(constant_read_node9[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node9)).to be_empty
        expect(no_method_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(no_method_error_class, :body).size).to eq(1)

        expect(scope_node6[:kind]).to eq(:scope)
        expect(scope_node6[:line]).to eql(17)
        expect(scope_node6[:fields].compact).to be_empty
        expect(populated_blocks(scope_node6).keys).to contain_exactly(:variables)
        expect(scope_node6[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node6, :variables).size).to eq(1)

        expect(variable_definition_node10[:kind]).to eq(:variable_definition)
        expect(variable_definition_node10[:line]).to be_nil
        expect(variable_definition_node10[:fields].compact.size).to eq(2)
        expect(variable_definition_node10[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node10[:fields].fetch(:type)).to eq(:"#<Class:NoMethodError>")
        expect(populated_blocks(variable_definition_node10)).to be_empty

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

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(20)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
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
        expect(begin_node[:fields].fetch(:type)).to eq(:String?)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(1)

        expect(interpolated_string_node[:kind]).to eq(:interpolated_string)
        expect(interpolated_string_node[:line]).to eql(22)
        expect(interpolated_string_node[:fields].compact).to be_empty
        expect(populated_blocks(interpolated_string_node).keys).to contain_exactly(:parts)
        expect(interpolated_string_node[:blocks][:parts][:reachable]).to be_nil
        expect(children(interpolated_string_node, :parts).size).to eq(1)

        expect(embedded_statements_node[:kind]).to eq(:embedded_statements)
        expect(embedded_statements_node[:line]).to eql(22)
        expect(embedded_statements_node[:fields].compact.size).to eq(3)
        expect(embedded_statements_node[:fields].fetch(:failure_class)).to eq(:NoMethodError)
        expect(embedded_statements_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(embedded_statements_node[:fields].fetch(:nil_callee)).to eql(to_s_method.fetch(:id))
        expect(populated_blocks(embedded_statements_node).keys).to contain_exactly(:body, :failures)
        expect(embedded_statements_node[:blocks][:body][:reachable]).to be_nil
        expect(children(embedded_statements_node, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(22)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(children(begin_node, :rescue_clauses).size).to eq(2)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(23)
        expect(rescue_node[:fields].compact.size).to eq(2)
        expect(rescue_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(rescue_node[:fields].fetch(:exception_class)).to eq(:Bar)
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node, :variables).size).to eq(1)

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:Bar)
        expect(populated_blocks(e_definition)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node, :statements).size).to eq(2)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(24)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Bar)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(24)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(23)
        expect(rescue_node2[:fields].compact.size).to eq(2)
        expect(rescue_node2[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(rescue_node2[:fields].fetch(:exception_class)).to eq(:NoMethodError)
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node2[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node2, :variables).size).to eq(1)

        expect(e_definition2[:kind]).to eq(:variable_definition)
        expect(e_definition2[:line]).to be_nil
        expect(e_definition2[:fields].compact.size).to eq(2)
        expect(e_definition2[:fields].fetch(:name)).to eq(:e)
        expect(e_definition2[:fields].fetch(:type)).to eq(:NoMethodError)
        expect(populated_blocks(e_definition2)).to be_empty
        expect(rescue_node2[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node2, :statements).size).to eq(2)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(24)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:NoMethodError)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(nil_node3[:kind]).to eq(:nil)
        expect(nil_node3[:line]).to eql(24)
        expect(nil_node3[:fields].compact).to be_empty
        expect(populated_blocks(nil_node3)).to be_empty

        expect(begin_node2[:kind]).to eq(:begin)
        expect(begin_node2[:line]).to eql(26)
        expect(begin_node2[:fields].compact.size).to eq(1)
        expect(begin_node2[:fields].fetch(:type)).to eq(:String)
        expect(populated_blocks(begin_node2).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node2[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node2, :statements).size).to eq(1)

        expect(interpolated_string_node2[:kind]).to eq(:interpolated_string)
        expect(interpolated_string_node2[:line]).to eql(27)
        expect(interpolated_string_node2[:fields].compact).to be_empty
        expect(populated_blocks(interpolated_string_node2).keys).to contain_exactly(:parts)
        expect(interpolated_string_node2[:blocks][:parts][:reachable]).to be_nil
        expect(children(interpolated_string_node2, :parts).size).to eq(1)

        expect(embedded_statements_node2[:kind]).to eq(:embedded_statements)
        expect(embedded_statements_node2[:line]).to eql(27)
        expect(embedded_statements_node2[:fields].compact.size).to eq(2)
        expect(embedded_statements_node2[:fields].fetch(:failure_class)).to eq(:NoMethodError)
        expect(embedded_statements_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(embedded_statements_node2).keys).to contain_exactly(:body)
        expect(embedded_statements_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(embedded_statements_node2, :body).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(27)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(children(begin_node2, :rescue_clauses).size).to eq(1)

        expect(rescue_node3[:kind]).to eq(:rescue)
        expect(rescue_node3[:line]).to eql(28)
        expect(rescue_node3[:fields].compact.size).to eq(1)
        expect(rescue_node3[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(populated_blocks(rescue_node3).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node3[:blocks][:exceptions][:reachable]).to be(false)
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

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(29)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node5)).to be_empty

        expect(nil_node4[:kind]).to eq(:nil)
        expect(nil_node4[:line]).to eql(29)
        expect(nil_node4[:fields].compact).to be_empty
        expect(populated_blocks(nil_node4)).to be_empty
      end
    end

    context "with Proc calls and a yield that a literal rejects or a nil block fails" do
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
        class Bar < StandardError
        end
        class Baz < StandardError
        end
        class ArgumentError < StandardError
        end
        class LocalJumpError < StandardError
        end
        c = true
        f = c ? ->(a, k: 1) { Primitive.raise_exception(Bar) } : ->(a, k:) { Primitive.raise_exception(Baz) }
        begin
          f.call(1)
        rescue => e
          e; nil
        end
        def y = yield(1)
        g = c ? proc { |a| a } : nil
        begin
          y(&g)
        rescue => e
          e; nil
        end
        begin
          proc(&g)
        rescue => e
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
      let(:object_class) { statements.fetch(1) }
      let(:object_class_scope) { children(object_class, :body).fetch(0) }
      let(:proc_method) { children(object_class_scope, :body).fetch(0) }
      let(:proc_method_scope) { children(proc_method, :body).fetch(0) }
      let(:return_value3) { children(proc_method_scope, :variables).fetch(1) }
      let(:proc_class) { statements.fetch(2) }
      let(:proc_class_scope) { children(proc_class, :body).fetch(0) }
      let(:call_method) { children(proc_class_scope, :body).fetch(0) }
      let(:call_method_scope) { children(call_method, :body).fetch(0) }
      let(:return_value4) { children(call_method_scope, :variables).fetch(1) }
      let(:return_value5) { children(call_method_scope, :variables).fetch(3) }
      let(:write_f) { statements.fetch(10) }
      let(:conditional) { children(write_f, :value).fetch(0) }
      let(:lambda_node) { children(conditional, :statements).fetch(0) }
      let(:lambda_node2) { children(conditional, :subsequent).fetch(0) }
      let(:c_definition) { variable_definitions.fetch(1) }
      let(:f_definition) { variable_definitions.fetch(2) }
      let(:lambda_scope) { children(lambda_node, :body).fetch(0) }
      let(:return_value6) { children(lambda_scope, :variables).fetch(2) }
      let(:a_definition) { children(lambda_scope, :variables).fetch(0) }
      let(:k_definition) { children(lambda_scope, :variables).fetch(1) }
      let(:lambda_node2_scope) { children(lambda_node2, :body).fetch(0) }
      let(:return_value7) { children(lambda_node2_scope, :variables).fetch(2) }
      let(:a_definition2) { children(lambda_node2_scope, :variables).fetch(0) }
      let(:k_definition2) { children(lambda_node2_scope, :variables).fetch(1) }
      let(:begin_node) { statements.fetch(11) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:e_definition) { children(rescue_node, :variables).fetch(0) }
      let(:rescue_node2) { children(begin_node, :rescue_clauses).fetch(1) }
      let(:e_definition2) { children(rescue_node2, :variables).fetch(0) }
      let(:y_method) { statements.fetch(12) }
      let(:y_method_scope) { children(y_method, :body).fetch(0) }
      let(:return_value8) { children(y_method_scope, :variables).fetch(1) }
      let(:return_value9) { children(y_method_scope, :variables).fetch(2) }
      let(:write_g) { statements.fetch(13) }
      let(:conditional2) { children(write_g, :value).fetch(0) }
      let(:proc_call) { children(conditional2, :statements).fetch(0) }
      let(:block_node) { children(proc_call, :block).fetch(0) }
      let(:g_definition) { variable_definitions.fetch(3) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value10) { children(block_scope, :variables).fetch(1) }
      let(:a_definition3) { children(block_scope, :variables).fetch(0) }
      let(:begin_node2) { statements.fetch(14) }
      let(:rescue_node3) { children(begin_node2, :rescue_clauses).fetch(0) }
      let(:e_definition3) { children(rescue_node3, :variables).fetch(0) }
      let(:begin_node3) { statements.fetch(15) }
      let(:rescue_node4) { children(begin_node3, :rescue_clauses).fetch(0) }
      let(:e_definition4) { children(rescue_node4, :variables).fetch(0) }
      let(:exception_class) { statements.fetch(3) }
      let(:standard_error_class) { statements.fetch(4) }
      let(:bar_class) { statements.fetch(5) }
      let(:baz_class) { statements.fetch(6) }
      let(:argument_error_class) { statements.fetch(7) }
      let(:local_jump_error_class) { statements.fetch(8) }
      let(:write_c) { statements.fetch(9) }
      let(:call_call) { children(begin_node, :statements).fetch(0) }
      let(:constant_read_node) { children(basic_object_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(basic_object_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(initialize_method_scope, :variables).fetch(0) }
      let(:variable_definition_node3) { children(initialize_method2_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(object_class, :constant_path).fetch(0) }
      let(:variable_definition_node4) { children(object_class_scope, :variables).fetch(0) }
      let(:variable_definition_node5) { children(proc_method_scope, :variables).fetch(0) }
      let(:constant_read_node3) { children(proc_class, :constant_path).fetch(0) }
      let(:variable_definition_node6) { children(proc_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(call_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node7) { children(call_method_scope, :variables).fetch(0) }
      let(:proc_call_node) { children(call_method_scope, :body).fetch(0) }
      let(:call_block_parameter) { children(call_method, :block_parameter).fetch(0) }
      let(:call_block_definition) { children(call_method_scope, :variables).fetch(2) }
      let(:call_block_argument) { children(proc_call_node, :block).fetch(0) }
      let(:call_block_read) { children(call_block_argument, :expression).fetch(0) }
      let(:argument_node) { children(proc_call_node, :arguments).fetch(0) }
      let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }
      let(:constant_read_node4) { children(exception_class, :constant_path).fetch(0) }
      let(:scope_node) { children(exception_class, :body).fetch(0) }
      let(:variable_definition_node8) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node5) { children(standard_error_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(standard_error_class, :body).fetch(0) }
      let(:variable_definition_node9) { children(scope_node2, :variables).fetch(0) }
      let(:constant_read_node6) { children(bar_class, :constant_path).fetch(0) }
      let(:scope_node3) { children(bar_class, :body).fetch(0) }
      let(:variable_definition_node10) { children(scope_node3, :variables).fetch(0) }
      let(:constant_read_node7) { children(baz_class, :constant_path).fetch(0) }
      let(:scope_node4) { children(baz_class, :body).fetch(0) }
      let(:variable_definition_node11) { children(scope_node4, :variables).fetch(0) }
      let(:constant_read_node8) { children(argument_error_class, :constant_path).fetch(0) }
      let(:scope_node5) { children(argument_error_class, :body).fetch(0) }
      let(:variable_definition_node12) { children(scope_node5, :variables).fetch(0) }
      let(:constant_read_node9) { children(local_jump_error_class, :constant_path).fetch(0) }
      let(:scope_node6) { children(local_jump_error_class, :body).fetch(0) }
      let(:variable_definition_node13) { children(scope_node6, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_c, :target).fetch(0) }
      let(:true_kind_node) { children(write_c, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_f, :target).fetch(0) }
      let(:local_variable_read_node2) { children(conditional, :predicate).fetch(0) }
      let(:lambda_node_block_names) { %i[positional_parameters keyword_parameters body] }
      let(:parameter_node2) { children(lambda_node, :positional_parameters).fetch(0) }
      let(:parameter_node3) { children(lambda_node, :keyword_parameters).fetch(0) }
      let(:integer_node) { children(parameter_node3, :value).fetch(0) }
      let(:raise_exception_node) { children(lambda_scope, :body).fetch(0) }
      let(:argument_node2) { children(raise_exception_node, :arguments).fetch(0) }
      let(:constant_read_node10) { children(argument_node2, :value).fetch(0) }
      let(:parameter_node4) { children(lambda_node2, :positional_parameters).fetch(0) }
      let(:parameter_node5) { children(lambda_node2, :keyword_parameters).fetch(0) }
      let(:raise_exception_node2) { children(lambda_node2_scope, :body).fetch(0) }
      let(:argument_node3) { children(raise_exception_node2, :arguments).fetch(0) }
      let(:constant_read_node11) { children(argument_node3, :value).fetch(0) }
      let(:local_variable_read_node3) { children(rescue_node, :statements).fetch(0) }
      let(:nil_node) { children(rescue_node, :statements).fetch(1) }
      let(:local_variable_read_node4) { children(rescue_node2, :statements).fetch(0) }
      let(:nil_node2) { children(rescue_node2, :statements).fetch(1) }
      let(:local_variable_read_node5) { children(call_call, :receiver).fetch(0) }
      let(:argument_node4) { children(call_call, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node4, :value).fetch(0) }
      let(:parameter_node6) { children(y_method, :block_parameter).fetch(0) }
      let(:variable_definition_node14) { children(y_method_scope, :variables).fetch(0) }
      let(:yield_node) { children(y_method_scope, :body).fetch(0) }
      let(:argument_node5) { children(yield_node, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node5, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_g, :target).fetch(0) }
      let(:local_variable_read_node6) { children(conditional2, :predicate).fetch(0) }
      let(:nil_node3) { children(conditional2, :subsequent).fetch(0) }
      let(:parameter_node7) { children(block_node, :positional_parameters).fetch(0) }
      let(:local_variable_read_node7) { children(block_scope, :body).fetch(0) }
      let(:call_node) { children(begin_node2, :statements).fetch(0) }
      let(:block_argument_node) { children(call_node, :block).fetch(0) }
      let(:local_variable_read_node8) { children(block_argument_node, :expression).fetch(0) }
      let(:local_variable_read_node9) { children(rescue_node3, :statements).fetch(0) }
      let(:nil_node4) { children(rescue_node3, :statements).fetch(1) }
      let(:call_node2) { children(begin_node3, :statements).fetch(0) }
      let(:block_argument_node2) { children(call_node2, :block).fetch(0) }
      let(:local_variable_read_node10) { children(block_argument_node2, :expression).fetch(0) }
      let(:local_variable_read_node11) { children(rescue_node4, :statements).fetch(0) }
      let(:nil_node5) { children(rescue_node4, :statements).fetch(1) }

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
        expect(c_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(c_definition)).to be_empty

        expect(f_definition[:kind]).to eq(:variable_definition)
        expect(f_definition[:line]).to be_nil
        expect(f_definition[:fields].compact.size).to eq(2)
        expect(f_definition[:fields].fetch(:name)).to eq(:f)
        expect(f_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32) -> never]")
        expect(populated_blocks(f_definition)).to be_empty

        expect(g_definition[:kind]).to eq(:variable_definition)
        expect(g_definition[:line]).to be_nil
        expect(g_definition[:fields].compact.size).to eq(2)
        expect(g_definition[:fields].fetch(:name)).to eq(:g)
        expect(g_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]?")
        expect(populated_blocks(g_definition)).to be_empty
        expect(statements.size).to eq(16)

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
        expect(children(basic_object_class_scope, :body).size).to eq(4)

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
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Baz)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value2)).to be_empty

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

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:Object>")
        expect(populated_blocks(variable_definition_node4)).to be_empty
        expect(object_class_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(object_class_scope, :body).size).to eq(1)

        expect(proc_method[:kind]).to eq(:method_definition)
        expect(proc_method[:line]).to eql(5)
        expect(proc_method[:fields].compact.size).to eq(4)
        expect(proc_method[:fields].fetch(:name)).to eq(:proc)
        expect(proc_method[:fields].fetch(:kind)).to eq(:builtin_def)
        expect(proc_method[:fields].fetch(:forwarding)).to be(false)
        expect(proc_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(proc_method).keys).to contain_exactly(:body)
        expect(proc_method[:blocks][:body][:reachable]).to be_nil
        expect(children(proc_method, :body).size).to eq(1)

        expect(proc_method_scope[:kind]).to eq(:scope)
        expect(proc_method_scope[:line]).to eql(5)
        expect(proc_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(proc_method_scope).keys).to contain_exactly(:variables)
        expect(proc_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(proc_method_scope, :variables).size).to eq(2)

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

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:Proc>")
        expect(populated_blocks(variable_definition_node6)).to be_empty
        expect(children(proc_class_scope, :body).size).to eq(1)

        expect(call_method[:kind]).to eq(:method_definition)
        expect(call_method[:line]).to eql(8)
        expect(call_method[:fields].compact.size).to eq(4)
        expect(call_method[:fields].fetch(:name)).to eq(:call)
        expect(call_method[:fields].fetch(:kind)).to eq(:def)
        expect(call_method[:fields].fetch(:forwarding)).to be(true)
        expect(call_method[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(call_method).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(call_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(call_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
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
        expect(call_method_scope[:line]).to eql(8)
        expect(call_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32) -> never]")
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:never)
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
        expect(proc_call_node[:line]).to eql(8)
        expect(proc_call_node[:fields].compact.size).to eq(3)
        expect(proc_call_node[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node[:fields][:callees]).to match([eql(lambda_node.fetch(:id)), eql(lambda_node2.fetch(:id))])
        expect(proc_call_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(proc_call_node).keys).to contain_exactly(:arguments, :block, :failures)
        expect(proc_call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(8)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(8)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty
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

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:"#<Class:Exception>")
        expect(populated_blocks(variable_definition_node8)).to be_empty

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

        expect(variable_definition_node9[:kind]).to eq(:variable_definition)
        expect(variable_definition_node9[:line]).to be_nil
        expect(variable_definition_node9[:fields].compact.size).to eq(2)
        expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node9[:fields].fetch(:type)).to eq(:"#<Class:StandardError>")
        expect(populated_blocks(variable_definition_node9)).to be_empty

        expect(bar_class[:kind]).to eq(:class)
        expect(bar_class[:line]).to eql(14)
        expect(bar_class[:fields].compact.size).to eq(2)
        expect(bar_class[:fields].fetch(:type)).to eq(:nil)
        expect(bar_class[:fields].fetch(:ancestors)).to eq(%i[Bar StandardError Exception Object BasicObject])
        expect(populated_blocks(bar_class).keys).to contain_exactly(:constant_path, :body)
        expect(bar_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(bar_class, :constant_path).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(14)
        expect(constant_read_node6[:fields].compact.size).to eq(2)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:Bar)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node6)).to be_empty
        expect(bar_class[:blocks][:body][:reachable]).to be_nil
        expect(children(bar_class, :body).size).to eq(1)

        expect(scope_node3[:kind]).to eq(:scope)
        expect(scope_node3[:line]).to eql(14)
        expect(scope_node3[:fields].compact).to be_empty
        expect(populated_blocks(scope_node3).keys).to contain_exactly(:variables)
        expect(scope_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node3, :variables).size).to eq(1)

        expect(variable_definition_node10[:kind]).to eq(:variable_definition)
        expect(variable_definition_node10[:line]).to be_nil
        expect(variable_definition_node10[:fields].compact.size).to eq(2)
        expect(variable_definition_node10[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node10[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
        expect(populated_blocks(variable_definition_node10)).to be_empty

        expect(baz_class[:kind]).to eq(:class)
        expect(baz_class[:line]).to eql(16)
        expect(baz_class[:fields].compact.size).to eq(2)
        expect(baz_class[:fields].fetch(:type)).to eq(:nil)
        expect(baz_class[:fields].fetch(:ancestors)).to eq(%i[Baz StandardError Exception Object BasicObject])
        expect(populated_blocks(baz_class).keys).to contain_exactly(:constant_path, :body)
        expect(baz_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(baz_class, :constant_path).size).to eq(1)

        expect(constant_read_node7[:kind]).to eq(:constant_read)
        expect(constant_read_node7[:line]).to eql(16)
        expect(constant_read_node7[:fields].compact.size).to eq(2)
        expect(constant_read_node7[:fields].fetch(:name)).to eq(:Baz)
        expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node7)).to be_empty
        expect(baz_class[:blocks][:body][:reachable]).to be_nil
        expect(children(baz_class, :body).size).to eq(1)

        expect(scope_node4[:kind]).to eq(:scope)
        expect(scope_node4[:line]).to eql(16)
        expect(scope_node4[:fields].compact).to be_empty
        expect(populated_blocks(scope_node4).keys).to contain_exactly(:variables)
        expect(scope_node4[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node4, :variables).size).to eq(1)

        expect(variable_definition_node11[:kind]).to eq(:variable_definition)
        expect(variable_definition_node11[:line]).to be_nil
        expect(variable_definition_node11[:fields].compact.size).to eq(2)
        expect(variable_definition_node11[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node11[:fields].fetch(:type)).to eq(:"#<Class:Baz>")
        expect(populated_blocks(variable_definition_node11)).to be_empty

        expect(argument_error_class[:kind]).to eq(:class)
        expect(argument_error_class[:line]).to eql(18)
        expect(argument_error_class[:fields].compact.size).to eq(2)
        expect(argument_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(argument_error_class[:fields].fetch(:ancestors)).to eq(%i[ArgumentError StandardError Exception Object
                                                                         BasicObject])
        expect(populated_blocks(argument_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(argument_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(argument_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node8[:kind]).to eq(:constant_read)
        expect(constant_read_node8[:line]).to eql(18)
        expect(constant_read_node8[:fields].compact.size).to eq(2)
        expect(constant_read_node8[:fields].fetch(:name)).to eq(:ArgumentError)
        expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node8)).to be_empty
        expect(argument_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(argument_error_class, :body).size).to eq(1)

        expect(scope_node5[:kind]).to eq(:scope)
        expect(scope_node5[:line]).to eql(18)
        expect(scope_node5[:fields].compact).to be_empty
        expect(populated_blocks(scope_node5).keys).to contain_exactly(:variables)
        expect(scope_node5[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node5, :variables).size).to eq(1)

        expect(variable_definition_node12[:kind]).to eq(:variable_definition)
        expect(variable_definition_node12[:line]).to be_nil
        expect(variable_definition_node12[:fields].compact.size).to eq(2)
        expect(variable_definition_node12[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node12[:fields].fetch(:type)).to eq(:"#<Class:ArgumentError>")
        expect(populated_blocks(variable_definition_node12)).to be_empty

        expect(local_jump_error_class[:kind]).to eq(:class)
        expect(local_jump_error_class[:line]).to eql(20)
        expect(local_jump_error_class[:fields].compact.size).to eq(2)
        expect(local_jump_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(local_jump_error_class[:fields].fetch(:ancestors)).to eq(%i[LocalJumpError StandardError Exception
                                                                           Object BasicObject])
        expect(populated_blocks(local_jump_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(local_jump_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(local_jump_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node9[:kind]).to eq(:constant_read)
        expect(constant_read_node9[:line]).to eql(20)
        expect(constant_read_node9[:fields].compact.size).to eq(2)
        expect(constant_read_node9[:fields].fetch(:name)).to eq(:LocalJumpError)
        expect(constant_read_node9[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node9)).to be_empty
        expect(local_jump_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(local_jump_error_class, :body).size).to eq(1)

        expect(scope_node6[:kind]).to eq(:scope)
        expect(scope_node6[:line]).to eql(20)
        expect(scope_node6[:fields].compact).to be_empty
        expect(populated_blocks(scope_node6).keys).to contain_exactly(:variables)
        expect(scope_node6[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node6, :variables).size).to eq(1)

        expect(variable_definition_node13[:kind]).to eq(:variable_definition)
        expect(variable_definition_node13[:line]).to be_nil
        expect(variable_definition_node13[:fields].compact.size).to eq(2)
        expect(variable_definition_node13[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node13[:fields].fetch(:type)).to eq(:"#<Class:LocalJumpError>")
        expect(populated_blocks(variable_definition_node13)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(22)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(22)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(22)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_f[:kind]).to eq(:write)
        expect(write_f[:line]).to eql(23)
        expect(write_f[:fields].compact).to be_empty
        expect(populated_blocks(write_f).keys).to contain_exactly(:target, :value)
        expect(write_f[:blocks][:target][:reachable]).to be_nil
        expect(children(write_f, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(23)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_f, :value).size).to eq(1)

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(23)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32) -> never]")
        expect(populated_blocks(conditional).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(conditional[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional, :predicate).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(23)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(conditional[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional, :statements).size).to eq(1)

        expect(lambda_node[:kind]).to eq(:lambda)
        expect(lambda_node[:line]).to eql(23)
        expect(lambda_node[:fields].compact.size).to eq(1)
        expect(lambda_node[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(lambda_node).keys).to contain_exactly(*lambda_node_block_names)
        expect(lambda_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(lambda_node, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(23)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(lambda_node[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(lambda_node, :keyword_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(23)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(parameter_node3).keys).to contain_exactly(:value)
        expect(parameter_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node3, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(23)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(children(lambda_node, :body).size).to eq(1)

        expect(lambda_scope[:kind]).to eq(:scope)
        expect(lambda_scope[:line]).to eql(23)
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

        expect(k_definition[:kind]).to eq(:variable_definition)
        expect(k_definition[:line]).to be_nil
        expect(k_definition[:fields].compact.size).to eq(2)
        expect(k_definition[:fields].fetch(:name)).to eq(:k)
        expect(k_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(k_definition)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value6)).to be_empty
        expect(children(lambda_scope, :body).size).to eq(1)

        expect(raise_exception_node[:kind]).to eq(:raise_exception)
        expect(raise_exception_node[:line]).to eql(23)
        expect(raise_exception_node[:fields].compact.size).to eq(3)
        expect(raise_exception_node[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node[:fields].fetch(:exception_class)).to eq(:Bar)
        expect(raise_exception_node[:fields].fetch(:callee)).to eql(initialize_method.fetch(:id))
        expect(populated_blocks(raise_exception_node).keys).to contain_exactly(:arguments)
        expect(raise_exception_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(23)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(constant_read_node10[:kind]).to eq(:constant_read)
        expect(constant_read_node10[:line]).to eql(23)
        expect(constant_read_node10[:fields].compact.size).to eq(4)
        expect(constant_read_node10[:fields].fetch(:name)).to eq(:Bar)
        expect(constant_read_node10[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node10[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
        expect(constant_read_node10[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node10)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional, :subsequent).size).to eq(1)

        expect(lambda_node2[:kind]).to eq(:lambda)
        expect(lambda_node2[:line]).to eql(23)
        expect(lambda_node2[:fields].compact.size).to eq(1)
        expect(lambda_node2[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(lambda_node2).keys).to contain_exactly(*lambda_node_block_names)
        expect(lambda_node2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(lambda_node2, :positional_parameters).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(23)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(lambda_node2[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(lambda_node2, :keyword_parameters).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(23)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(k_definition2.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(children(lambda_node2, :body).size).to eq(1)

        expect(lambda_node2_scope[:kind]).to eq(:scope)
        expect(lambda_node2_scope[:line]).to eql(23)
        expect(lambda_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(lambda_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(lambda_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(lambda_node2_scope, :variables).size).to eq(3)

        expect(a_definition2[:kind]).to eq(:variable_definition)
        expect(a_definition2[:line]).to be_nil
        expect(a_definition2[:fields].compact.size).to eq(1)
        expect(a_definition2[:fields].fetch(:name)).to eq(:a)
        expect(populated_blocks(a_definition2)).to be_empty

        expect(k_definition2[:kind]).to eq(:variable_definition)
        expect(k_definition2[:line]).to be_nil
        expect(k_definition2[:fields].compact.size).to eq(1)
        expect(k_definition2[:fields].fetch(:name)).to eq(:k)
        expect(populated_blocks(k_definition2)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value7)).to be_empty
        expect(children(lambda_node2_scope, :body).size).to eq(1)

        expect(raise_exception_node2[:kind]).to eq(:raise_exception)
        expect(raise_exception_node2[:line]).to eql(23)
        expect(raise_exception_node2[:fields].compact.size).to eq(3)
        expect(raise_exception_node2[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node2[:fields].fetch(:exception_class)).to eq(:Baz)
        expect(raise_exception_node2[:fields].fetch(:callee)).to eql(initialize_method2.fetch(:id))
        expect(populated_blocks(raise_exception_node2).keys).to contain_exactly(:arguments)
        expect(raise_exception_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node2, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(23)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(constant_read_node11[:kind]).to eq(:constant_read)
        expect(constant_read_node11[:line]).to eql(23)
        expect(constant_read_node11[:fields].compact.size).to eq(4)
        expect(constant_read_node11[:fields].fetch(:name)).to eq(:Baz)
        expect(constant_read_node11[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node11[:fields].fetch(:type)).to eq(:"#<Class:Baz>")
        expect(constant_read_node11[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node11)).to be_empty

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(24)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:rescue_clauses, :statements)
        expect(children(begin_node, :rescue_clauses).size).to eq(2)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(26)
        expect(rescue_node[:fields].compact.size).to eq(2)
        expect(rescue_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(rescue_node[:fields].fetch(:exception_class)).to eq(:Bar)
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node, :variables).size).to eq(1)

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:Bar)
        expect(populated_blocks(e_definition)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node, :statements).size).to eq(2)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(27)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Bar)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(27)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(26)
        expect(rescue_node2[:fields].compact.size).to eq(2)
        expect(rescue_node2[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(rescue_node2[:fields].fetch(:exception_class)).to eq(:ArgumentError)
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node2[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node2, :variables).size).to eq(1)

        expect(e_definition2[:kind]).to eq(:variable_definition)
        expect(e_definition2[:line]).to be_nil
        expect(e_definition2[:fields].compact.size).to eq(2)
        expect(e_definition2[:fields].fetch(:name)).to eq(:e)
        expect(e_definition2[:fields].fetch(:type)).to eq(:ArgumentError)
        expect(populated_blocks(e_definition2)).to be_empty
        expect(rescue_node2[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node2, :statements).size).to eq(2)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(27)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:ArgumentError)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(27)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty
        expect(children(begin_node, :statements).size).to eq(1)

        expect(call_call[:kind]).to eq(:call)
        expect(call_call[:line]).to eql(25)
        expect(call_call[:fields].compact.size).to eq(6)
        expect(call_call[:fields].fetch(:name)).to eq(:call)
        expect(call_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_call[:fields].fetch(:forwarding)).to be(false)
        expect(call_call[:fields].fetch(:attribute_write)).to be(false)
        expect(call_call[:fields].fetch(:callee)).to eql(call_method.fetch(:id))
        expect(call_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_call).keys).to contain_exactly(:receiver, :arguments)
        expect(call_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_call, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(25)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:"Proc[(Int32, k: Int32) -> never]")
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(call_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(25)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(25)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(y_method[:kind]).to eq(:method_definition)
        expect(y_method[:line]).to eql(29)
        expect(y_method[:fields].compact.size).to eq(4)
        expect(y_method[:fields].fetch(:name)).to eq(:y)
        expect(y_method[:fields].fetch(:kind)).to eq(:def)
        expect(y_method[:fields].fetch(:forwarding)).to be(false)
        expect(y_method[:fields].fetch(:return_variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(y_method).keys).to contain_exactly(:block_parameter, :body)
        expect(y_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y_method, :block_parameter).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to be_nil
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(children(y_method, :body).size).to eq(1)

        expect(y_method_scope[:kind]).to eq(:scope)
        expect(y_method_scope[:line]).to eql(29)
        expect(y_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(y_method_scope).keys).to contain_exactly(:variables, :body)
        expect(y_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node14[:kind]).to eq(:variable_definition)
        expect(variable_definition_node14[:line]).to be_nil
        expect(variable_definition_node14[:fields].compact.size).to eq(2)
        expect(variable_definition_node14[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node14[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node14)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value8)).to be_empty

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact.size).to eq(1)
        expect(return_value9[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]?")
        expect(populated_blocks(return_value9)).to be_empty
        expect(y_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method_scope, :body).size).to eq(1)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(29)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value9.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(yield_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(yield_node).keys).to contain_exactly(:arguments, :failures)
        expect(yield_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node, :arguments).size).to eq(1)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(29)
        expect(argument_node5[:fields].compact).to be_empty
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(29)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(write_g[:kind]).to eq(:write)
        expect(write_g[:line]).to eql(30)
        expect(write_g[:fields].compact).to be_empty
        expect(populated_blocks(write_g).keys).to contain_exactly(:target, :value)
        expect(write_g[:blocks][:target][:reachable]).to be_nil
        expect(children(write_g, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(30)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(g_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_g, :value).size).to eq(1)

        expect(conditional2[:kind]).to eq(:if)
        expect(conditional2[:line]).to eql(30)
        expect(conditional2[:fields].compact.size).to eq(1)
        expect(conditional2[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]?")
        expect(populated_blocks(conditional2).keys).to contain_exactly(:predicate, :subsequent, :statements)
        expect(conditional2[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional2, :predicate).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(30)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(conditional2[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional2, :subsequent).size).to eq(1)

        expect(nil_node3[:kind]).to eq(:nil)
        expect(nil_node3[:line]).to eql(30)
        expect(nil_node3[:fields].compact).to be_empty
        expect(populated_blocks(nil_node3)).to be_empty
        expect(conditional2[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional2, :statements).size).to eq(1)

        expect(proc_call[:kind]).to eq(:call)
        expect(proc_call[:line]).to eql(30)
        expect(proc_call[:fields].compact.size).to eq(6)
        expect(proc_call[:fields].fetch(:name)).to eq(:proc)
        expect(proc_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(proc_call[:fields].fetch(:forwarding)).to be(false)
        expect(proc_call[:fields].fetch(:attribute_write)).to be(false)
        expect(proc_call[:fields].fetch(:callee)).to eql(proc_method.fetch(:id))
        expect(proc_call[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(proc_call).keys).to contain_exactly(:block)
        expect(children(proc_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(30)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node7[:kind]).to eq(:parameter)
        expect(parameter_node7[:line]).to eql(30)
        expect(parameter_node7[:fields].compact.size).to eq(1)
        expect(parameter_node7[:fields].fetch(:variable)).to eql(a_definition3.fetch(:id))
        expect(populated_blocks(parameter_node7)).to be_empty
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(30)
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

        expect(return_value10[:kind]).to eq(:variable_definition)
        expect(return_value10[:line]).to be_nil
        expect(return_value10[:fields].compact.size).to eq(1)
        expect(return_value10[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value10)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(30)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(a_definition3.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node7)).to be_empty

        expect(begin_node2[:kind]).to eq(:begin)
        expect(begin_node2[:line]).to eql(31)
        expect(begin_node2[:fields].compact.size).to eq(1)
        expect(begin_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(begin_node2).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node2[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node2, :statements).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(32)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:y)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(y_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:block)
        expect(call_node[:blocks][:block][:reachable]).to be_nil
        expect(children(call_node, :block).size).to eq(1)

        expect(block_argument_node[:kind]).to eq(:block_argument)
        expect(block_argument_node[:line]).to eql(32)
        expect(block_argument_node[:fields].compact).to be_empty
        expect(populated_blocks(block_argument_node).keys).to contain_exactly(:expression)
        expect(block_argument_node[:blocks][:expression][:reachable]).to be_nil
        expect(children(block_argument_node, :expression).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(32)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(g_definition.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]?")
        expect(populated_blocks(local_variable_read_node8)).to be_empty
        expect(children(begin_node2, :rescue_clauses).size).to eq(1)

        expect(rescue_node3[:kind]).to eq(:rescue)
        expect(rescue_node3[:line]).to eql(33)
        expect(rescue_node3[:fields].compact.size).to eq(2)
        expect(rescue_node3[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(rescue_node3[:fields].fetch(:exception_class)).to eq(:LocalJumpError)
        expect(populated_blocks(rescue_node3).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node3[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node3, :variables).size).to eq(1)

        expect(e_definition3[:kind]).to eq(:variable_definition)
        expect(e_definition3[:line]).to be_nil
        expect(e_definition3[:fields].compact.size).to eq(2)
        expect(e_definition3[:fields].fetch(:name)).to eq(:e)
        expect(e_definition3[:fields].fetch(:type)).to eq(:LocalJumpError)
        expect(populated_blocks(e_definition3)).to be_empty
        expect(rescue_node3[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node3, :statements).size).to eq(2)

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(34)
        expect(local_variable_read_node9[:fields].compact.size).to eq(2)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(local_variable_read_node9[:fields].fetch(:type)).to eq(:LocalJumpError)
        expect(populated_blocks(local_variable_read_node9)).to be_empty

        expect(nil_node4[:kind]).to eq(:nil)
        expect(nil_node4[:line]).to eql(34)
        expect(nil_node4[:fields].compact).to be_empty
        expect(populated_blocks(nil_node4)).to be_empty

        expect(begin_node3[:kind]).to eq(:begin)
        expect(begin_node3[:line]).to eql(36)
        expect(begin_node3[:fields].compact.size).to eq(1)
        expect(begin_node3[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]?")
        expect(populated_blocks(begin_node3).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node3[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node3, :statements).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(37)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:proc)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(proc_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(call_node2).keys).to contain_exactly(:block, :failures)
        expect(call_node2[:blocks][:block][:reachable]).to be_nil
        expect(children(call_node2, :block).size).to eq(1)

        expect(block_argument_node2[:kind]).to eq(:block_argument)
        expect(block_argument_node2[:line]).to eql(37)
        expect(block_argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(block_argument_node2).keys).to contain_exactly(:expression)
        expect(block_argument_node2[:blocks][:expression][:reachable]).to be_nil
        expect(children(block_argument_node2, :expression).size).to eq(1)

        expect(local_variable_read_node10[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node10[:line]).to eql(37)
        expect(local_variable_read_node10[:fields].compact.size).to eq(2)
        expect(local_variable_read_node10[:fields].fetch(:variable)).to eql(g_definition.fetch(:id))
        expect(local_variable_read_node10[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]?")
        expect(populated_blocks(local_variable_read_node10)).to be_empty
        expect(children(begin_node3, :rescue_clauses).size).to eq(1)

        expect(rescue_node4[:kind]).to eq(:rescue)
        expect(rescue_node4[:line]).to eql(38)
        expect(rescue_node4[:fields].compact.size).to eq(2)
        expect(rescue_node4[:fields].fetch(:variable)).to eql(e_definition4.fetch(:id))
        expect(rescue_node4[:fields].fetch(:exception_class)).to eq(:ArgumentError)
        expect(populated_blocks(rescue_node4).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node4[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node4[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node4, :variables).size).to eq(1)

        expect(e_definition4[:kind]).to eq(:variable_definition)
        expect(e_definition4[:line]).to be_nil
        expect(e_definition4[:fields].compact.size).to eq(2)
        expect(e_definition4[:fields].fetch(:name)).to eq(:e)
        expect(e_definition4[:fields].fetch(:type)).to eq(:ArgumentError)
        expect(populated_blocks(e_definition4)).to be_empty
        expect(rescue_node4[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node4, :statements).size).to eq(2)

        expect(local_variable_read_node11[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node11[:line]).to eql(39)
        expect(local_variable_read_node11[:fields].compact.size).to eq(2)
        expect(local_variable_read_node11[:fields].fetch(:variable)).to eql(e_definition4.fetch(:id))
        expect(local_variable_read_node11[:fields].fetch(:type)).to eq(:ArgumentError)
        expect(populated_blocks(local_variable_read_node11)).to be_empty

        expect(nil_node5[:kind]).to eq(:nil)
        expect(nil_node5[:line]).to eql(39)
        expect(nil_node5[:fields].compact).to be_empty
        expect(populated_blocks(nil_node5)).to be_empty
      end
    end

    context "with reads of value constants, class constants and class variables of one and two owners" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
        end
        class StandardError < Exception
        end
        class NameError < StandardError
        end
        class RuntimeError < StandardError
        end
        X = 1
        class A
          @@v = 1
          def self.read = @@v
        end
        class B < A
          @@v = 2
          def self.read = @@v
        end
        begin
          X
          A
        rescue => e
          e; nil
        end
        begin
          X &&= 2
        rescue => e
          e; nil
        end
        begin
          A.read
        rescue => e
          e; nil
        end
        begin
          B.read
        rescue => e
          e; nil
        end
        begin
          Y &&= 2
        rescue => e
          e; nil
        end
      RUBY

      let(:a_class) { statements.fetch(7) }
      let(:a_class_scope) { children(a_class, :body).fetch(0) }
      let(:read_method) { children(a_class_scope, :body).fetch(1) }
      let(:read_method_scope) { children(read_method, :body).fetch(0) }
      let(:return_value) { children(read_method_scope, :variables).fetch(1) }
      let(:self_definition2) { children(a_class_scope, :variables).fetch(0) }
      let(:b_class) { statements.fetch(8) }
      let(:b_class_scope) { children(b_class, :body).fetch(0) }
      let(:read_method2) { children(b_class_scope, :body).fetch(1) }
      let(:read_method2_scope) { children(read_method2, :body).fetch(0) }
      let(:return_value2) { children(read_method2_scope, :variables).fetch(1) }
      let(:self_definition3) { children(b_class_scope, :variables).fetch(0) }
      let(:begin_node) { statements.fetch(9) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:e_definition) { children(rescue_node, :variables).fetch(0) }
      let(:begin_node2) { statements.fetch(10) }
      let(:rescue_node2) { children(begin_node2, :rescue_clauses).fetch(0) }
      let(:e_definition2) { children(rescue_node2, :variables).fetch(0) }
      let(:begin_node3) { statements.fetch(11) }
      let(:rescue_node3) { children(begin_node3, :rescue_clauses).fetch(0) }
      let(:e_definition3) { children(rescue_node3, :variables).fetch(0) }
      let(:begin_node4) { statements.fetch(12) }
      let(:rescue_node4) { children(begin_node4, :rescue_clauses).fetch(0) }
      let(:e_definition4) { children(rescue_node4, :variables).fetch(0) }
      let(:rescue_node5) { children(begin_node4, :rescue_clauses).fetch(1) }
      let(:e_definition5) { children(rescue_node5, :variables).fetch(0) }
      let(:begin_node5) { statements.fetch(13) }
      let(:rescue_node6) { children(begin_node5, :rescue_clauses).fetch(0) }
      let(:e_definition6) { children(rescue_node6, :variables).fetch(0) }
      let(:exception_class) { statements.fetch(2) }
      let(:standard_error_class) { statements.fetch(3) }
      let(:name_error_class) { statements.fetch(4) }
      let(:runtime_error_class) { statements.fetch(5) }
      let(:assignment) { statements.fetch(6) }
      let(:assignment2) { children(a_class_scope, :body).fetch(0) }
      let(:assignment3) { children(b_class_scope, :body).fetch(0) }
      let(:constant_read_node) { children(exception_class, :constant_path).fetch(0) }
      let(:scope_node) { children(exception_class, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node2) { children(standard_error_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(standard_error_class, :body).fetch(0) }
      let(:variable_definition_node2) { children(scope_node2, :variables).fetch(0) }
      let(:constant_read_node3) { children(name_error_class, :constant_path).fetch(0) }
      let(:scope_node3) { children(name_error_class, :body).fetch(0) }
      let(:variable_definition_node3) { children(scope_node3, :variables).fetch(0) }
      let(:constant_read_node4) { children(runtime_error_class, :constant_path).fetch(0) }
      let(:scope_node4) { children(runtime_error_class, :body).fetch(0) }
      let(:variable_definition_node4) { children(scope_node4, :variables).fetch(0) }
      let(:constant_target_node) { children(assignment, :target).fetch(0) }
      let(:integer_node) { children(assignment, :value).fetch(0) }
      let(:constant_read_node5) { children(a_class, :constant_path).fetch(0) }
      let(:class_variable_target_node) { children(assignment2, :target).fetch(0) }
      let(:integer_node2) { children(assignment2, :value).fetch(0) }
      let(:local_variable_read_node) { children(read_method, :receiver).fetch(0) }
      let(:variable_definition_node5) { children(read_method_scope, :variables).fetch(0) }
      let(:class_variable_read_node) { children(read_method_scope, :body).fetch(0) }
      let(:constant_read_node6) { children(b_class, :constant_path).fetch(0) }
      let(:class_variable_target_node2) { children(assignment3, :target).fetch(0) }
      let(:integer_node3) { children(assignment3, :value).fetch(0) }
      let(:local_variable_read_node2) { children(read_method2, :receiver).fetch(0) }
      let(:variable_definition_node6) { children(read_method2_scope, :variables).fetch(0) }
      let(:class_variable_read_node2) { children(read_method2_scope, :body).fetch(0) }
      let(:constant_read_node7) { children(begin_node, :statements).fetch(0) }
      let(:constant_read_node8) { children(begin_node, :statements).fetch(1) }
      let(:local_variable_read_node3) { children(rescue_node, :statements).fetch(0) }
      let(:nil_node) { children(rescue_node, :statements).fetch(1) }
      let(:and_write_node) { children(begin_node2, :statements).fetch(0) }
      let(:constant_target_node2) { children(and_write_node, :target).fetch(0) }
      let(:integer_node4) { children(and_write_node, :value).fetch(0) }
      let(:local_variable_read_node4) { children(rescue_node2, :statements).fetch(0) }
      let(:nil_node2) { children(rescue_node2, :statements).fetch(1) }
      let(:call_node) { children(begin_node3, :statements).fetch(0) }
      let(:constant_read_node9) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_read_node5) { children(rescue_node3, :statements).fetch(0) }
      let(:nil_node3) { children(rescue_node3, :statements).fetch(1) }
      let(:call_node2) { children(begin_node4, :statements).fetch(0) }
      let(:constant_read_node10) { children(call_node2, :receiver).fetch(0) }
      let(:local_variable_read_node6) { children(rescue_node4, :statements).fetch(0) }
      let(:nil_node4) { children(rescue_node4, :statements).fetch(1) }
      let(:local_variable_read_node7) { children(rescue_node5, :statements).fetch(0) }
      let(:nil_node5) { children(rescue_node5, :statements).fetch(1) }
      let(:and_write_node2) { children(begin_node5, :statements).fetch(0) }
      let(:constant_target_node3) { children(and_write_node2, :target).fetch(0) }
      let(:integer_node5) { children(and_write_node2, :value).fetch(0) }
      let(:local_variable_read_node8) { children(rescue_node6, :statements).fetch(0) }
      let(:nil_node6) { children(rescue_node6, :statements).fetch(1) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.drop(2).size).to eq(12)

        expect(exception_class[:kind]).to eq(:class)
        expect(exception_class[:line]).to eql(5)
        expect(exception_class[:fields].compact.size).to eq(2)
        expect(exception_class[:fields].fetch(:type)).to eq(:nil)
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
        expect(exception_class[:blocks][:body][:reachable]).to be_nil
        expect(children(exception_class, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(5)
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
        expect(standard_error_class[:line]).to eql(7)
        expect(standard_error_class[:fields].compact.size).to eq(2)
        expect(standard_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(standard_error_class[:fields].fetch(:ancestors)).to eq(%i[StandardError Exception Object BasicObject])
        expect(populated_blocks(standard_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(standard_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(standard_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(7)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:StandardError)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(standard_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(standard_error_class, :body).size).to eq(1)

        expect(scope_node2[:kind]).to eq(:scope)
        expect(scope_node2[:line]).to eql(7)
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

        expect(name_error_class[:kind]).to eq(:class)
        expect(name_error_class[:line]).to eql(9)
        expect(name_error_class[:fields].compact.size).to eq(2)
        expect(name_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(name_error_class[:fields].fetch(:ancestors)).to eq(%i[NameError StandardError Exception Object
                                                                     BasicObject])
        expect(populated_blocks(name_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(name_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(name_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(9)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:NameError)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(name_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(name_error_class, :body).size).to eq(1)

        expect(scope_node3[:kind]).to eq(:scope)
        expect(scope_node3[:line]).to eql(9)
        expect(scope_node3[:fields].compact).to be_empty
        expect(populated_blocks(scope_node3).keys).to contain_exactly(:variables)
        expect(scope_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node3, :variables).size).to eq(1)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:NameError>")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(runtime_error_class[:kind]).to eq(:class)
        expect(runtime_error_class[:line]).to eql(11)
        expect(runtime_error_class[:fields].compact.size).to eq(2)
        expect(runtime_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(runtime_error_class[:fields].fetch(:ancestors)).to eq(%i[RuntimeError StandardError Exception Object
                                                                        BasicObject])
        expect(populated_blocks(runtime_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(runtime_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(runtime_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(11)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:RuntimeError)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(runtime_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(runtime_error_class, :body).size).to eq(1)

        expect(scope_node4[:kind]).to eq(:scope)
        expect(scope_node4[:line]).to eql(11)
        expect(scope_node4[:fields].compact).to be_empty
        expect(populated_blocks(scope_node4).keys).to contain_exactly(:variables)
        expect(scope_node4[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node4, :variables).size).to eq(1)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:RuntimeError>")
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(assignment[:kind]).to eq(:write)
        expect(assignment[:line]).to eql(13)
        expect(assignment[:fields].compact).to be_empty
        expect(populated_blocks(assignment).keys).to contain_exactly(:target, :value)
        expect(assignment[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment, :target).size).to eq(1)

        expect(constant_target_node[:kind]).to eq(:constant_target)
        expect(constant_target_node[:line]).to eql(13)
        expect(constant_target_node[:fields].compact.size).to eq(3)
        expect(constant_target_node[:fields].fetch(:name)).to eq(:X)
        expect(constant_target_node[:fields].fetch(:qualified)).to be(false)
        expect(constant_target_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(constant_target_node)).to be_empty
        expect(assignment[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(13)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(a_class[:kind]).to eq(:class)
        expect(a_class[:line]).to eql(14)
        expect(a_class[:fields].compact.size).to eq(1)
        expect(a_class[:fields].fetch(:ancestors)).to eq(%i[A Object BasicObject])
        expect(populated_blocks(a_class).keys).to contain_exactly(:constant_path, :body)
        expect(a_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(a_class, :constant_path).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(14)
        expect(constant_read_node5[:fields].compact.size).to eq(2)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node5)).to be_empty
        expect(children(a_class, :body).size).to eq(1)

        expect(a_class_scope[:kind]).to eq(:scope)
        expect(a_class_scope[:line]).to eql(14)
        expect(a_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(a_class_scope).keys).to contain_exactly(:variables, :body)
        expect(a_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(a_class_scope, :variables).size).to eq(1)

        expect(self_definition2[:kind]).to eq(:variable_definition)
        expect(self_definition2[:line]).to be_nil
        expect(self_definition2[:fields].compact.size).to eq(2)
        expect(self_definition2[:fields].fetch(:name)).to eq(:self)
        expect(self_definition2[:fields].fetch(:type)).to eq(:"#<Class:A>")
        expect(populated_blocks(self_definition2)).to be_empty
        expect(children(a_class_scope, :body).size).to eq(2)

        expect(assignment2[:kind]).to eq(:write)
        expect(assignment2[:line]).to eql(15)
        expect(assignment2[:fields].compact).to be_empty
        expect(populated_blocks(assignment2).keys).to contain_exactly(:target, :value)
        expect(assignment2[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment2, :target).size).to eq(1)

        expect(class_variable_target_node[:kind]).to eq(:class_variable_target)
        expect(class_variable_target_node[:line]).to eql(15)
        expect(class_variable_target_node[:fields].compact.size).to eq(3)
        expect(class_variable_target_node[:fields].fetch(:name)).to eq(:@@v)
        expect(class_variable_target_node[:fields].fetch(:type)).to eq(:Int32)
        expect(class_variable_target_node[:fields].fetch(:owners)).to match([:A])
        expect(populated_blocks(class_variable_target_node)).to be_empty
        expect(assignment2[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(15)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(read_method[:kind]).to eq(:method_definition)
        expect(read_method[:line]).to eql(16)
        expect(read_method[:fields].compact.size).to eq(4)
        expect(read_method[:fields].fetch(:name)).to eq(:read)
        expect(read_method[:fields].fetch(:kind)).to eq(:def)
        expect(read_method[:fields].fetch(:forwarding)).to be(false)
        expect(read_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(read_method).keys).to contain_exactly(:receiver, :body)
        expect(read_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(read_method, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(16)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(read_method[:blocks][:body][:reachable]).to be_nil
        expect(children(read_method, :body).size).to eq(1)

        expect(read_method_scope[:kind]).to eq(:scope)
        expect(read_method_scope[:line]).to eql(16)
        expect(read_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(read_method_scope).keys).to contain_exactly(:variables, :body)
        expect(read_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(read_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:A>")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(read_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(read_method_scope, :body).size).to eq(1)

        expect(class_variable_read_node[:kind]).to eq(:class_variable_read)
        expect(class_variable_read_node[:line]).to eql(16)
        expect(class_variable_read_node[:fields].compact.size).to eq(3)
        expect(class_variable_read_node[:fields].fetch(:name)).to eq(:@@v)
        expect(class_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(class_variable_read_node[:fields].fetch(:owners)).to match([:A])
        expect(populated_blocks(class_variable_read_node).keys).to contain_exactly(:failures)

        expect(b_class[:kind]).to eq(:class)
        expect(b_class[:line]).to eql(18)
        expect(b_class[:fields].compact.size).to eq(1)
        expect(b_class[:fields].fetch(:ancestors)).to eq(%i[B A Object BasicObject])
        expect(populated_blocks(b_class).keys).to contain_exactly(:constant_path, :body)
        expect(b_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(b_class, :constant_path).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(18)
        expect(constant_read_node6[:fields].compact.size).to eq(2)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node6)).to be_empty
        expect(children(b_class, :body).size).to eq(1)

        expect(b_class_scope[:kind]).to eq(:scope)
        expect(b_class_scope[:line]).to eql(18)
        expect(b_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(b_class_scope).keys).to contain_exactly(:variables, :body)
        expect(b_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(b_class_scope, :variables).size).to eq(1)

        expect(self_definition3[:kind]).to eq(:variable_definition)
        expect(self_definition3[:line]).to be_nil
        expect(self_definition3[:fields].compact.size).to eq(2)
        expect(self_definition3[:fields].fetch(:name)).to eq(:self)
        expect(self_definition3[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(populated_blocks(self_definition3)).to be_empty
        expect(children(b_class_scope, :body).size).to eq(2)

        expect(assignment3[:kind]).to eq(:write)
        expect(assignment3[:line]).to eql(19)
        expect(assignment3[:fields].compact).to be_empty
        expect(populated_blocks(assignment3).keys).to contain_exactly(:target, :value, :failures)
        expect(assignment3[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment3, :target).size).to eq(1)

        expect(class_variable_target_node2[:kind]).to eq(:class_variable_target)
        expect(class_variable_target_node2[:line]).to eql(19)
        expect(class_variable_target_node2[:fields].compact.size).to eq(3)
        expect(class_variable_target_node2[:fields].fetch(:name)).to eq(:@@v)
        expect(class_variable_target_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(class_variable_target_node2[:fields].fetch(:owners)).to match(%i[B A])
        expect(populated_blocks(class_variable_target_node2)).to be_empty
        expect(assignment3[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(19)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(read_method2[:kind]).to eq(:method_definition)
        expect(read_method2[:line]).to eql(20)
        expect(read_method2[:fields].compact.size).to eq(4)
        expect(read_method2[:fields].fetch(:name)).to eq(:read)
        expect(read_method2[:fields].fetch(:kind)).to eq(:def)
        expect(read_method2[:fields].fetch(:forwarding)).to be(false)
        expect(read_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(read_method2).keys).to contain_exactly(:receiver, :body)
        expect(read_method2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(read_method2, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(20)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(read_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(read_method2, :body).size).to eq(1)

        expect(read_method2_scope[:kind]).to eq(:scope)
        expect(read_method2_scope[:line]).to eql(20)
        expect(read_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(read_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(read_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(read_method2_scope, :variables).size).to eq(2)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value2)).to be_empty
        expect(read_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(read_method2_scope, :body).size).to eq(1)

        expect(class_variable_read_node2[:kind]).to eq(:class_variable_read)
        expect(class_variable_read_node2[:line]).to eql(20)
        expect(class_variable_read_node2[:fields].compact.size).to eq(3)
        expect(class_variable_read_node2[:fields].fetch(:name)).to eq(:@@v)
        expect(class_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(class_variable_read_node2[:fields].fetch(:owners)).to match(%i[B A])
        expect(populated_blocks(class_variable_read_node2).keys).to contain_exactly(:failures)

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(22)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:"#<Class:A>?")
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(2)

        expect(constant_read_node7[:kind]).to eq(:constant_read)
        expect(constant_read_node7[:line]).to eql(23)
        expect(constant_read_node7[:fields].compact.size).to eq(4)
        expect(constant_read_node7[:fields].fetch(:name)).to eq(:X)
        expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node7[:fields].fetch(:type)).to eq(:Int32)
        expect(constant_read_node7[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node7).keys).to contain_exactly(:failures)

        expect(constant_read_node8[:kind]).to eq(:constant_read)
        expect(constant_read_node8[:line]).to eql(24)
        expect(constant_read_node8[:fields].compact.size).to eq(4)
        expect(constant_read_node8[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node8[:fields].fetch(:type)).to eq(:"#<Class:A>")
        expect(constant_read_node8[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node8)).to be_empty
        expect(children(begin_node, :rescue_clauses).size).to eq(1)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(25)
        expect(rescue_node[:fields].compact.size).to eq(2)
        expect(rescue_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(rescue_node[:fields].fetch(:exception_class)).to eq(:NameError)
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node, :variables).size).to eq(1)

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:NameError)
        expect(populated_blocks(e_definition)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node, :statements).size).to eq(2)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(26)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:NameError)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(26)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(begin_node2[:kind]).to eq(:begin)
        expect(begin_node2[:line]).to eql(28)
        expect(begin_node2[:fields].compact.size).to eq(1)
        expect(begin_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(begin_node2).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node2[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node2, :statements).size).to eq(1)

        expect(and_write_node[:kind]).to eq(:and_write)
        expect(and_write_node[:line]).to eql(29)
        expect(and_write_node[:fields].compact.size).to eq(1)
        expect(and_write_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(and_write_node).keys).to contain_exactly(:target, :value, :failures)
        expect(and_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(and_write_node, :target).size).to eq(1)

        expect(constant_target_node2[:kind]).to eq(:constant_target)
        expect(constant_target_node2[:line]).to eql(29)
        expect(constant_target_node2[:fields].compact.size).to eq(4)
        expect(constant_target_node2[:fields].fetch(:name)).to eq(:X)
        expect(constant_target_node2[:fields].fetch(:qualified)).to be(false)
        expect(constant_target_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(constant_target_node2[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_target_node2)).to be_empty
        expect(and_write_node[:blocks][:value][:reachable]).to be(true)
        expect(children(and_write_node, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(29)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node4)).to be_empty
        expect(children(begin_node2, :rescue_clauses).size).to eq(1)

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(30)
        expect(rescue_node2[:fields].compact.size).to eq(2)
        expect(rescue_node2[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(rescue_node2[:fields].fetch(:exception_class)).to eq(:NameError)
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node2[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node2, :variables).size).to eq(1)

        expect(e_definition2[:kind]).to eq(:variable_definition)
        expect(e_definition2[:line]).to be_nil
        expect(e_definition2[:fields].compact.size).to eq(2)
        expect(e_definition2[:fields].fetch(:name)).to eq(:e)
        expect(e_definition2[:fields].fetch(:type)).to eq(:NameError)
        expect(populated_blocks(e_definition2)).to be_empty
        expect(rescue_node2[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node2, :statements).size).to eq(2)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(31)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:NameError)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(31)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty

        expect(begin_node3[:kind]).to eq(:begin)
        expect(begin_node3[:line]).to eql(33)
        expect(begin_node3[:fields].compact.size).to eq(1)
        expect(begin_node3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(begin_node3).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node3[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node3, :statements).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(34)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:read)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(read_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(constant_read_node9[:kind]).to eq(:constant_read)
        expect(constant_read_node9[:line]).to eql(34)
        expect(constant_read_node9[:fields].compact.size).to eq(4)
        expect(constant_read_node9[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node9[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node9[:fields].fetch(:type)).to eq(:"#<Class:A>")
        expect(constant_read_node9[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node9)).to be_empty
        expect(children(begin_node3, :rescue_clauses).size).to eq(1)

        expect(rescue_node3[:kind]).to eq(:rescue)
        expect(rescue_node3[:line]).to eql(35)
        expect(rescue_node3[:fields].compact.size).to eq(2)
        expect(rescue_node3[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(rescue_node3[:fields].fetch(:exception_class)).to eq(:NameError)
        expect(populated_blocks(rescue_node3).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node3[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node3, :variables).size).to eq(1)

        expect(e_definition3[:kind]).to eq(:variable_definition)
        expect(e_definition3[:line]).to be_nil
        expect(e_definition3[:fields].compact.size).to eq(2)
        expect(e_definition3[:fields].fetch(:name)).to eq(:e)
        expect(e_definition3[:fields].fetch(:type)).to eq(:NameError)
        expect(populated_blocks(e_definition3)).to be_empty
        expect(rescue_node3[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node3, :statements).size).to eq(2)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(36)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:NameError)
        expect(populated_blocks(local_variable_read_node5)).to be_empty

        expect(nil_node3[:kind]).to eq(:nil)
        expect(nil_node3[:line]).to eql(36)
        expect(nil_node3[:fields].compact).to be_empty
        expect(populated_blocks(nil_node3)).to be_empty

        expect(begin_node4[:kind]).to eq(:begin)
        expect(begin_node4[:line]).to eql(38)
        expect(begin_node4[:fields].compact.size).to eq(1)
        expect(begin_node4[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(begin_node4).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node4[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node4, :statements).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(39)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:read)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(read_method2.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(constant_read_node10[:kind]).to eq(:constant_read)
        expect(constant_read_node10[:line]).to eql(39)
        expect(constant_read_node10[:fields].compact.size).to eq(4)
        expect(constant_read_node10[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node10[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node10[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(constant_read_node10[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node10)).to be_empty
        expect(children(begin_node4, :rescue_clauses).size).to eq(2)

        expect(rescue_node4[:kind]).to eq(:rescue)
        expect(rescue_node4[:line]).to eql(40)
        expect(rescue_node4[:fields].compact.size).to eq(2)
        expect(rescue_node4[:fields].fetch(:variable)).to eql(e_definition4.fetch(:id))
        expect(rescue_node4[:fields].fetch(:exception_class)).to eq(:NameError)
        expect(populated_blocks(rescue_node4).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node4[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node4[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node4, :variables).size).to eq(1)

        expect(e_definition4[:kind]).to eq(:variable_definition)
        expect(e_definition4[:line]).to be_nil
        expect(e_definition4[:fields].compact.size).to eq(2)
        expect(e_definition4[:fields].fetch(:name)).to eq(:e)
        expect(e_definition4[:fields].fetch(:type)).to eq(:NameError)
        expect(populated_blocks(e_definition4)).to be_empty
        expect(rescue_node4[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node4, :statements).size).to eq(2)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(41)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(e_definition4.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:NameError)
        expect(populated_blocks(local_variable_read_node6)).to be_empty

        expect(nil_node4[:kind]).to eq(:nil)
        expect(nil_node4[:line]).to eql(41)
        expect(nil_node4[:fields].compact).to be_empty
        expect(populated_blocks(nil_node4)).to be_empty

        expect(rescue_node5[:kind]).to eq(:rescue)
        expect(rescue_node5[:line]).to eql(40)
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

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(41)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(e_definition5.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:RuntimeError)
        expect(populated_blocks(local_variable_read_node7)).to be_empty

        expect(nil_node5[:kind]).to eq(:nil)
        expect(nil_node5[:line]).to eql(41)
        expect(nil_node5[:fields].compact).to be_empty
        expect(populated_blocks(nil_node5)).to be_empty

        expect(begin_node5[:kind]).to eq(:begin)
        expect(begin_node5[:line]).to eql(43)
        expect(begin_node5[:fields].compact.size).to eq(1)
        expect(begin_node5[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(begin_node5).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node5[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node5, :statements).size).to eq(1)

        expect(and_write_node2[:kind]).to eq(:and_write)
        expect(and_write_node2[:line]).to eql(44)
        expect(and_write_node2[:fields].compact.size).to eq(1)
        expect(and_write_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(and_write_node2).keys).to contain_exactly(:target, :value, :failures)
        expect(and_write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(and_write_node2, :target).size).to eq(1)

        expect(constant_target_node3[:kind]).to eq(:constant_target)
        expect(constant_target_node3[:line]).to eql(44)
        expect(constant_target_node3[:fields].compact.size).to eq(4)
        expect(constant_target_node3[:fields].fetch(:name)).to eq(:Y)
        expect(constant_target_node3[:fields].fetch(:qualified)).to be(false)
        expect(constant_target_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(constant_target_node3[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_target_node3)).to be_empty
        expect(and_write_node2[:blocks][:value][:reachable]).to be(true)
        expect(children(and_write_node2, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(44)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node5)).to be_empty
        expect(children(begin_node5, :rescue_clauses).size).to eq(1)

        expect(rescue_node6[:kind]).to eq(:rescue)
        expect(rescue_node6[:line]).to eql(45)
        expect(rescue_node6[:fields].compact.size).to eq(2)
        expect(rescue_node6[:fields].fetch(:variable)).to eql(e_definition6.fetch(:id))
        expect(rescue_node6[:fields].fetch(:exception_class)).to eq(:NameError)
        expect(populated_blocks(rescue_node6).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node6[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node6[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node6, :variables).size).to eq(1)

        expect(e_definition6[:kind]).to eq(:variable_definition)
        expect(e_definition6[:line]).to be_nil
        expect(e_definition6[:fields].compact.size).to eq(2)
        expect(e_definition6[:fields].fetch(:name)).to eq(:e)
        expect(e_definition6[:fields].fetch(:type)).to eq(:NameError)
        expect(populated_blocks(e_definition6)).to be_empty
        expect(rescue_node6[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node6, :statements).size).to eq(2)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(46)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(e_definition6.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:NameError)
        expect(populated_blocks(local_variable_read_node8)).to be_empty

        expect(nil_node6[:kind]).to eq(:nil)
        expect(nil_node6[:line]).to eql(46)
        expect(nil_node6[:fields].compact).to be_empty
        expect(populated_blocks(nil_node6)).to be_empty
      end
    end

    context "with an element write that may fall outside the array" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        class Exception
        end
        class StandardError < Exception
        end
        class IndexError < StandardError
        end
        class RangeError < StandardError
        end
        a = [1]
        begin
          a[0] = 2
        rescue => e
          e; nil
        end
      RUBY

      let(:array_class) { statements.fetch(2) }
      let(:array_class_scope) { children(array_class, :body).fetch(0) }
      let(:operator_method) { children(array_class_scope, :body).fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value) { children(operator_method_scope, :variables).fetch(3) }
      let(:index_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:value_definition) { children(operator_method_scope, :variables).fetch(2) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:begin_node) { statements.fetch(8) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:e_definition) { children(rescue_node, :variables).fetch(0) }
      let(:rescue_node2) { children(begin_node, :rescue_clauses).fetch(1) }
      let(:e_definition2) { children(rescue_node2, :variables).fetch(0) }
      let(:exception_class) { statements.fetch(3) }
      let(:standard_error_class) { statements.fetch(4) }
      let(:index_error_class) { statements.fetch(5) }
      let(:range_error_class) { statements.fetch(6) }
      let(:write_a) { statements.fetch(7) }
      let(:operator_call) { children(begin_node, :statements).fetch(0) }
      let(:constant_read_node) { children(array_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(array_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:parameter_node2) { children(operator_method, :positional_parameters).fetch(1) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:primitive_call_node) { children(operator_method_scope, :body).fetch(0) }
      let(:argument_node) { children(primitive_call_node, :arguments).fetch(0) }
      let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(primitive_call_node, :arguments).fetch(1) }
      let(:local_variable_read_node2) { children(argument_node2, :value).fetch(0) }
      let(:constant_read_node2) { children(exception_class, :constant_path).fetch(0) }
      let(:scope_node) { children(exception_class, :body).fetch(0) }
      let(:variable_definition_node3) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node3) { children(standard_error_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(standard_error_class, :body).fetch(0) }
      let(:variable_definition_node4) { children(scope_node2, :variables).fetch(0) }
      let(:constant_read_node4) { children(index_error_class, :constant_path).fetch(0) }
      let(:scope_node3) { children(index_error_class, :body).fetch(0) }
      let(:variable_definition_node5) { children(scope_node3, :variables).fetch(0) }
      let(:constant_read_node5) { children(range_error_class, :constant_path).fetch(0) }
      let(:scope_node4) { children(range_error_class, :body).fetch(0) }
      let(:variable_definition_node6) { children(scope_node4, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:array_node) { children(write_a, :value).fetch(0) }
      let(:integer_node) { children(array_node, :elements).fetch(0) }
      let(:local_variable_read_node3) { children(rescue_node, :statements).fetch(0) }
      let(:nil_node) { children(rescue_node, :statements).fetch(1) }
      let(:local_variable_read_node4) { children(rescue_node2, :statements).fetch(0) }
      let(:nil_node2) { children(rescue_node2, :statements).fetch(1) }
      let(:local_variable_read_node5) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node3) { children(operator_call, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node3, :value).fetch(0) }
      let(:argument_node4) { children(operator_call, :arguments).fetch(1) }
      let(:integer_node3) { children(argument_node4, :value).fetch(0) }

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
        expect(a_definition[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(a_definition)).to be_empty
        expect(statements.drop(2).size).to eq(7)

        expect(array_class[:kind]).to eq(:class)
        expect(array_class[:line]).to eql(5)
        expect(array_class[:fields].compact.size).to eq(1)
        expect(array_class[:fields].fetch(:ancestors)).to eq(%i[Array Object BasicObject])
        expect(populated_blocks(array_class).keys).to contain_exactly(:constant_path, :body)
        expect(array_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(array_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Array)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(array_class, :body).size).to eq(1)

        expect(array_class_scope[:kind]).to eq(:scope)
        expect(array_class_scope[:line]).to eql(5)
        expect(array_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(array_class_scope).keys).to contain_exactly(:variables, :body)
        expect(array_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(array_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Array>")
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(children(array_class_scope, :body).size).to eq(1)

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(6)
        expect(operator_method[:fields].compact.size).to eq(4)
        expect(operator_method[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_method[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(2)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(index_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(6)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(value_definition.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(6)
        expect(operator_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(index_definition[:kind]).to eq(:variable_definition)
        expect(index_definition[:line]).to be_nil
        expect(index_definition[:fields].compact.size).to eq(2)
        expect(index_definition[:fields].fetch(:name)).to eq(:index)
        expect(index_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(index_definition)).to be_empty

        expect(value_definition[:kind]).to eq(:variable_definition)
        expect(value_definition[:line]).to be_nil
        expect(value_definition[:fields].compact.size).to eq(2)
        expect(value_definition[:fields].fetch(:name)).to eq(:value)
        expect(value_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(value_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(children(operator_method_scope, :body).size).to eq(1)

        expect(primitive_call_node[:kind]).to eq(:primitive_call)
        expect(primitive_call_node[:line]).to eql(7)
        expect(primitive_call_node[:fields].compact.size).to eq(1)
        expect(primitive_call_node[:fields].fetch(:name)).to eq(:array_store)
        expect(populated_blocks(primitive_call_node).keys).to contain_exactly(:arguments, :failures)
        expect(primitive_call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(primitive_call_node, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(7)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(7)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(index_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(7)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(7)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(value_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(exception_class[:kind]).to eq(:class)
        expect(exception_class[:line]).to eql(10)
        expect(exception_class[:fields].compact.size).to eq(2)
        expect(exception_class[:fields].fetch(:type)).to eq(:nil)
        expect(exception_class[:fields].fetch(:ancestors)).to eq(%i[Exception Object BasicObject])
        expect(populated_blocks(exception_class).keys).to contain_exactly(:constant_path, :body)
        expect(exception_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(exception_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(10)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Exception)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(exception_class[:blocks][:body][:reachable]).to be_nil
        expect(children(exception_class, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(10)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:Exception>")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(standard_error_class[:kind]).to eq(:class)
        expect(standard_error_class[:line]).to eql(12)
        expect(standard_error_class[:fields].compact.size).to eq(2)
        expect(standard_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(standard_error_class[:fields].fetch(:ancestors)).to eq(%i[StandardError Exception Object BasicObject])
        expect(populated_blocks(standard_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(standard_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(standard_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(12)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:StandardError)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(standard_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(standard_error_class, :body).size).to eq(1)

        expect(scope_node2[:kind]).to eq(:scope)
        expect(scope_node2[:line]).to eql(12)
        expect(scope_node2[:fields].compact).to be_empty
        expect(populated_blocks(scope_node2).keys).to contain_exactly(:variables)
        expect(scope_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node2, :variables).size).to eq(1)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:StandardError>")
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(index_error_class[:kind]).to eq(:class)
        expect(index_error_class[:line]).to eql(14)
        expect(index_error_class[:fields].compact.size).to eq(2)
        expect(index_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(index_error_class[:fields].fetch(:ancestors)).to eq(%i[IndexError StandardError Exception Object
                                                                      BasicObject])
        expect(populated_blocks(index_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(index_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(index_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(14)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:IndexError)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(index_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(index_error_class, :body).size).to eq(1)

        expect(scope_node3[:kind]).to eq(:scope)
        expect(scope_node3[:line]).to eql(14)
        expect(scope_node3[:fields].compact).to be_empty
        expect(populated_blocks(scope_node3).keys).to contain_exactly(:variables)
        expect(scope_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node3, :variables).size).to eq(1)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:IndexError>")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(range_error_class[:kind]).to eq(:class)
        expect(range_error_class[:line]).to eql(16)
        expect(range_error_class[:fields].compact.size).to eq(2)
        expect(range_error_class[:fields].fetch(:type)).to eq(:nil)
        expect(range_error_class[:fields].fetch(:ancestors)).to eq(%i[RangeError StandardError Exception Object
                                                                      BasicObject])
        expect(populated_blocks(range_error_class).keys).to contain_exactly(:constant_path, :body)
        expect(range_error_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(range_error_class, :constant_path).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(16)
        expect(constant_read_node5[:fields].compact.size).to eq(2)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:RangeError)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node5)).to be_empty
        expect(range_error_class[:blocks][:body][:reachable]).to be_nil
        expect(children(range_error_class, :body).size).to eq(1)

        expect(scope_node4[:kind]).to eq(:scope)
        expect(scope_node4[:line]).to eql(16)
        expect(scope_node4[:fields].compact).to be_empty
        expect(populated_blocks(scope_node4).keys).to contain_exactly(:variables)
        expect(scope_node4[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node4, :variables).size).to eq(1)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:RangeError>")
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(18)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(18)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(array_node[:kind]).to eq(:array)
        expect(array_node[:line]).to eql(18)
        expect(array_node[:fields].compact.size).to eq(1)
        expect(array_node[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(array_node).keys).to contain_exactly(:elements)
        expect(array_node[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node, :elements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(18)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(19)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:rescue_clauses, :statements)
        expect(children(begin_node, :rescue_clauses).size).to eq(2)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(21)
        expect(rescue_node[:fields].compact.size).to eq(2)
        expect(rescue_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(rescue_node[:fields].fetch(:exception_class)).to eq(:IndexError)
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node, :variables).size).to eq(1)

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:IndexError)
        expect(populated_blocks(e_definition)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node, :statements).size).to eq(2)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(22)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:IndexError)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(22)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(21)
        expect(rescue_node2[:fields].compact.size).to eq(2)
        expect(rescue_node2[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(rescue_node2[:fields].fetch(:exception_class)).to eq(:RangeError)
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node2[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node2, :variables).size).to eq(1)

        expect(e_definition2[:kind]).to eq(:variable_definition)
        expect(e_definition2[:line]).to be_nil
        expect(e_definition2[:fields].compact.size).to eq(2)
        expect(e_definition2[:fields].fetch(:name)).to eq(:e)
        expect(e_definition2[:fields].fetch(:type)).to eq(:RangeError)
        expect(populated_blocks(e_definition2)).to be_empty
        expect(rescue_node2[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node2, :statements).size).to eq(2)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(22)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:RangeError)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(22)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty
        expect(children(begin_node, :statements).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(20)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(true)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(20)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(2)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(20)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(index_definition.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(20)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(20)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(value_definition.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(20)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node3)).to be_empty
      end
    end

    context "with calls whose value path or nil path fails at run time" do
      let(:source) { <<~RUBY }
        #{prelude}class NilClass
          def two(a, b = 2) = a
          def add(other) = other
        end
        class Integer
          Primitive.native_def :add, function: :add, returns: Int, parameters: { self: Int, other: Int }
          def one = 1
          def two(a, b) = b
          def add_nil(other) = add(other)
        end
        class Exception
          def initialize = nil
        end
        class NameError < Exception
        end
        class NoMethodError < NameError
        end
        class ArgumentError < Exception
        end
        class TypeError < Exception
        end
        c = true
        y = c ? 1 : nil
        1.one
        y.one
        y.two(1)
        y.add(1.5)
        1.add(y)
        N = 1
        N
      RUBY

      let(:calls) { statements.select { it[:kind] == :call } }
      let(:failure_classes) { calls.map { |call| call[:fields].values_at(:failure_class, :nil_failure_class) } }
      let(:failures) { children(tree, :failures) }
      let(:failure_scopes) { failures.map { children(it, :body).fetch(0) } }
      let(:raises) { failure_scopes.map { children(it, :body).fetch(0) } }
      let(:failure_callees) { raises.map { it[:fields].fetch(:callee) } }
      let(:methods) { nodes_of_kind(tree, :method_definition).to_h { [it.fetch(:id), it] } }
      let(:scopes) { failure_callees.map { children(methods.fetch(it), :body).fetch(0) } }
      let(:receivers) { scopes.map { children(it, :variables).fetch(0) } }
      let(:failure_names) { %i[NoMethodError ArgumentError TypeError NameError] }

      it do
        expect(failure_classes)
          .to eq([[nil, nil], [nil, :NoMethodError], [:ArgumentError, nil], [:TypeError, nil], [nil, nil]])
      end

      it { expect(raises.map { it[:kind] }).to all(eq(:raise_exception)) }

      it { expect(raises.map { it[:fields].fetch(:exception_class) }).to eq(failure_names) }

      it { expect(failure_callees.map { methods.fetch(it)[:fields].fetch(:name) }).to all(eq(:initialize)) }
      it { expect(receivers.map { it[:fields].fetch(:type) }).to eq(failure_names) }
    end

    context "with expressions that raise an exception without a raise" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Exception
          def initialize = nil
        end
        class NameError < Exception
        end
        class NoMethodError < Exception
        end
        class ArgumentError < Exception
        end
        class LocalJumpError < Exception
        end
        class TypeError < Exception
        end
        class RuntimeError < Exception
        end
        class IndexError < Exception
        end
        class RangeError < Exception
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class Array
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        class Numeric
          Primitive.native_def :add, function: :add, returns: Int, parameters: { self: Int, other: Int }
        end
        class Integer < Numeric
          def add(other) = super(other)
          def one = 1
          def to_s = "1"
        end
        class A
          @@v = 1
          def self.read = @@v
        end
        class B < A
          @@v = 2
          def self.default = @@v ||= 3
        end
        c = true
        y = c ? 1 : nil
        y.one
        1.add(y)
        "\#{y}"
        [1, 2][0] = 3
        N &&= 2
        N = 1
        N
        A.read
        B.default
        a = 1.5
        a..2
        Primitive.raise_exception if c
        f = c ? ->(k: 1) { k } : ->(k:) { k }
        f.call
        def hand = yield
        hand(&(c ? proc { 1 } : nil))
        def back = proc { return 1 }
        back.call
        def keep(&b) = b
        keep { break 1 }.call
      RUBY

      let(:failure_names) { children(tree, :failures).to_h { [it.fetch(:id), it[:fields].fetch(:name)] } }
      let(:nodes) { expected_names.to_h { |kind, _names| [kind, nodes_of_kind(tree, kind)] } }
      let(:failures) { nodes.transform_values { |found| found.flat_map { children(it, :failures) } } }
      let(:names) { failures.transform_values { |found| found.map { failure_names[it[:fields].fetch(:callee)] } } }

      let(:expected_names) do
        {
          call: %i[NoMethodError], super: %i[TypeError], embedded_statements: %i[NoMethodError],
          primitive_call: %i[IndexError RangeError], and_write: %i[NameError], constant_read: %i[NameError],
          class_variable_read: %i[NameError], write: %i[RuntimeError], or_write: %i[RuntimeError],
          range: %i[ArgumentError], raise_exception: %i[RuntimeError], proc_call: %i[ArgumentError],
          yield: %i[LocalJumpError], return: %i[LocalJumpError], break: %i[LocalJumpError]
        }
      end

      it { expect(names).to eq(expected_names) }
    end

    context "with interpolations whose value or nil has no to_s" do
      let(:source) { <<~'RUBY' }
        class BasicObject
        end
        class Object < BasicObject
        end
        class NilClass
          def to_s = ""
        end
        class Float
          def to_s = ""
        end
        c = true
        "#{c ? 1 : nil}"
        "#{1.5}"
        "#{"a"}"
      RUBY

      let(:embedded) { nodes_of_kind(tree, :embedded_statements) }
      let(:failure_classes) { embedded.map { |node| node[:fields].values_at(:failure_class, :nil_failure_class) } }

      it { expect(failure_classes).to eq([[:NoMethodError, nil], [nil, nil], [nil, nil]]) }
    end

    context "with a raise without arguments in a method and a failure whose class the program does not define" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        class RuntimeError < StandardError
        end
        def again = Primitive.raise_exception
        N = 1
        N
        again
      RUBY

      let(:failures) { children(tree, :failures) }

      it { expect(failures.map { it[:fields].fetch(:name) }).to eq(%i[RuntimeError]) }
    end

    context "with a read of an array at an index that may be nil" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class TypeError < Exception
        end
        class Array
          def [](index) = Primitive.array_element(index)
        end
        [1, 2][true ? 1 : nil]
      RUBY

      let(:failures) { children(tree, :failures) }

      it { expect(failures.map { it[:fields].fetch(:name) }).to eq(%i[TypeError]) }
    end

    context "with a read of an array at an index that is never nil" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class TypeError < Exception
        end
        class Array
          def [](index) = Primitive.array_element(index)
        end
        [1, 2][0]
      RUBY

      it { expect(children(tree, :failures)).to be_empty }
    end

    context "with an assignment to an element of an array at an index that may be nil" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class IndexError < Exception
        end
        class RangeError < Exception
        end
        class TypeError < Exception
        end
        class Array
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        a = [1, 2]
        a[true ? 1 : nil] = 3
      RUBY

      let(:failures) { children(tree, :failures) }

      it { expect(failures.map { it[:fields].fetch(:name) }).to eq(%i[TypeError IndexError RangeError]) }
    end

    context "with a range from a Float that a variable holds" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class ArgumentError < Exception
        end
        a = 1.5
        a..2
      RUBY

      let(:failures) { children(tree, :failures) }

      it { expect(failures.map { it[:fields].fetch(:name) }).to eq(%i[ArgumentError]) }
    end

    context "with ranges that have a literal, an integer or no value at each end" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class ArgumentError < Exception
        end
        a = 1.5
        b = 1
        1.5..2.5
        b..2.5
        nil..a
        a..
      RUBY

      it { expect(children(tree, :failures)).to be_empty }
    end

    context "with failures whose exception class raises in initialize or takes a required argument" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class Foo < Exception
        end
        class NameError < Exception
          def initialize = Primitive.raise_exception(Foo)
        end
        class NoMethodError < Exception
          def initialize(name) = nil
        end
        class Integer
          def one = 1
        end
        N = 1
        c = true
        y = c ? 1 : nil
        begin
          N
        rescue Foo
          2
        end
        y.one
      RUBY

      let(:failures) { children(tree, :failures) }
      let(:raises) { failures.map { children(children(it, :body).fetch(0), :body).fetch(0) } }
      let(:rescue_node) { nodes_of_kind(tree, :rescue).fetch(0) }

      it { expect(rescue_node[:blocks][:statements][:reachable]).to be(true) }
      it { expect(raises.map { it[:fields].fetch(:failure_class) }).to eq([nil, :ArgumentError]) }
    end
  end
end
