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

    let(:true_kind) { true.to_s.to_sym }

    context "with an operator assignment to a local variable whose operator returns a 64-bit integer" do
      let(:source) { <<~RUBY }
        class Integer
          def +(other) = other
        end
        a = 1
        b = (a += 2_147_483_648)
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value) { children(operator_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:b_definition) { variable_definitions.fetch(2) }
      let(:write_a) { statements.fetch(1) }
      let(:write_b) { statements.fetch(2) }
      let(:write_a2) { children(write_b, :value).fetch(0) }
      let(:operator_call) { children(write_a2, :value).fetch(0) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(operator_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:integer_node) { children(write_a, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_b, :target).fetch(0) }
      let(:local_variable_target_node3) { children(write_a2, :target).fetch(0) }
      let(:local_variable_read_node2) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node) { children(operator_call, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node, :value).fetch(0) }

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

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(2)
        expect(operator_method[:fields].compact.size).to eq(4)
        expect(operator_method[:fields].fetch(:name)).to eq(:+)
        expect(operator_method[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(2)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(2)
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

        expect(other_definition[:kind]).to eq(:variable_definition)
        expect(other_definition[:line]).to be_nil
        expect(other_definition[:fields].compact.size).to eq(2)
        expect(other_definition[:fields].fetch(:name)).to eq(:other)
        expect(other_definition[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(other_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(return_value)).to be_empty
        expect(operator_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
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
        expect(children(write_b, :value).size).to eq(1)

        expect(write_a2[:kind]).to eq(:write)
        expect(write_a2[:line]).to eql(5)
        expect(write_a2[:fields].compact).to be_empty
        expect(populated_blocks(write_a2).keys).to contain_exactly(:target, :value)
        expect(write_a2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a2, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(5)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_a2, :value).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(5)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:+)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(5)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(5)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(5)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2_147_483_648)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with an attribute assignment whose setter returns a value of another type" do
      let(:source) { <<~RUBY }
        class Integer
          def x=(v)
            1
          end
        end
        r = (2.x = 1.5)
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:x_method) { children(integer_class_scope, :body).fetch(0) }
      let(:x_method_scope) { children(x_method, :body).fetch(0) }
      let(:return_value) { children(x_method_scope, :variables).fetch(2) }
      let(:v_definition) { children(x_method_scope, :variables).fetch(1) }
      let(:r_definition) { variable_definitions.fetch(1) }
      let(:write_r) { statements.fetch(1) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(x_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(x_method_scope, :variables).fetch(0) }
      let(:integer_node) { children(x_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_r, :target).fetch(0) }
      let(:call_node) { children(write_r, :value).fetch(0) }
      let(:integer_node2) { children(call_node, :receiver).fetch(0) }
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

        expect(r_definition[:kind]).to eq(:variable_definition)
        expect(r_definition[:line]).to be_nil
        expect(r_definition[:fields].compact.size).to eq(2)
        expect(r_definition[:fields].fetch(:name)).to eq(:r)
        expect(r_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(r_definition)).to be_empty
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

        expect(x_method[:kind]).to eq(:method_definition)
        expect(x_method[:line]).to eql(2)
        expect(x_method[:fields].compact.size).to eq(4)
        expect(x_method[:fields].fetch(:name)).to eq(:x=)
        expect(x_method[:fields].fetch(:kind)).to eq(:def)
        expect(x_method[:fields].fetch(:forwarding)).to be(false)
        expect(x_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(x_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(x_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(x_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(2)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(x_method[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method, :body).size).to eq(1)

        expect(x_method_scope[:kind]).to eq(:scope)
        expect(x_method_scope[:line]).to eql(2)
        expect(x_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(x_method_scope).keys).to contain_exactly(:variables, :body)
        expect(x_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(x_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(v_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(x_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(3)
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

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(6)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:x=)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(true)
        expect(call_node[:fields].fetch(:callee)).to eql(x_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(6)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(6)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(6)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty
      end
    end

    context "with an index assignment" do
      let(:source) { <<~RUBY }
        class Integer
          def []=(i, v)
            i
          end
        end
        r = (2[1] = 2.5)
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value) { children(operator_method_scope, :variables).fetch(3) }
      let(:i_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:v_definition) { children(operator_method_scope, :variables).fetch(2) }
      let(:r_definition) { variable_definitions.fetch(1) }
      let(:write_r) { statements.fetch(1) }
      let(:operator_call) { children(write_r, :value).fetch(0) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:parameter_node2) { children(operator_method, :positional_parameters).fetch(1) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(operator_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_r, :target).fetch(0) }
      let(:integer_node) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node) { children(operator_call, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(operator_call, :arguments).fetch(1) }
      let(:float_node) { children(argument_node2, :value).fetch(0) }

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

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(2)
        expect(operator_method[:fields].compact.size).to eq(4)
        expect(operator_method[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_method[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(2)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(2)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(2)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(2)
        expect(operator_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(i_definition[:kind]).to eq(:variable_definition)
        expect(i_definition[:line]).to be_nil
        expect(i_definition[:fields].compact.size).to eq(2)
        expect(i_definition[:fields].fetch(:name)).to eq(:i)
        expect(i_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(v_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(operator_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(3)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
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

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(6)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(true)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(6)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(i_definition.fetch(:id))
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
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(6)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node)).to be_empty
      end
    end

    context "with assignments to an attribute and to an index of a receiver that may be nil" do
      let(:source) { <<~RUBY }
        class NilClass
          def x=(v)
            v
          end
        end
        class Integer
          def x=(v)
            v
          end
          def []=(i, v)
            v
          end
        end
        t = true
        a = (t ? 1 : nil)
        a.x = 2
        a[0] = 3
      RUBY

      let(:nil_class) { statements.fetch(0) }
      let(:nil_class_scope) { children(nil_class, :body).fetch(0) }
      let(:x_method) { children(nil_class_scope, :body).fetch(0) }
      let(:x_method_scope) { children(x_method, :body).fetch(0) }
      let(:return_value) { children(x_method_scope, :variables).fetch(2) }
      let(:v_definition) { children(x_method_scope, :variables).fetch(1) }
      let(:integer_class) { statements.fetch(1) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:x_method2) { children(integer_class_scope, :body).fetch(0) }
      let(:x_method2_scope) { children(x_method2, :body).fetch(0) }
      let(:return_value2) { children(x_method2_scope, :variables).fetch(2) }
      let(:v_definition2) { children(x_method2_scope, :variables).fetch(1) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(1) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value3) { children(operator_method_scope, :variables).fetch(3) }
      let(:i_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:v_definition3) { children(operator_method_scope, :variables).fetch(2) }
      let(:t_definition) { variable_definitions.fetch(1) }
      let(:a_definition) { variable_definitions.fetch(2) }
      let(:write_t) { statements.fetch(2) }
      let(:write_a) { statements.fetch(3) }
      let(:x_call) { statements.fetch(4) }
      let(:operator_call) { statements.fetch(5) }
      let(:constant_read_node) { children(nil_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(nil_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(x_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(x_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(x_method_scope, :body).fetch(0) }
      let(:constant_read_node2) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node3) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(x_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(x_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(x_method2_scope, :body).fetch(0) }
      let(:parameter_node3) { children(operator_method, :positional_parameters).fetch(0) }
      let(:parameter_node4) { children(operator_method, :positional_parameters).fetch(1) }
      let(:variable_definition_node5) { children(operator_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node3) { children(operator_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_a, :target).fetch(0) }
      let(:if_node) { children(write_a, :value).fetch(0) }
      let(:local_variable_read_node4) { children(if_node, :predicate).fetch(0) }
      let(:integer_node) { children(if_node, :statements).fetch(0) }
      let(:nil_node) { children(if_node, :subsequent).fetch(0) }
      let(:local_variable_read_node5) { children(x_call, :receiver).fetch(0) }
      let(:argument_node) { children(x_call, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node, :value).fetch(0) }
      let(:local_variable_read_node6) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node2) { children(operator_call, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node2, :value).fetch(0) }
      let(:argument_node3) { children(operator_call, :arguments).fetch(1) }
      let(:integer_node4) { children(argument_node3, :value).fetch(0) }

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
        expect(t_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(t_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(a_definition)).to be_empty
        expect(statements.size).to eq(6)

        expect(nil_class[:kind]).to eq(:class)
        expect(nil_class[:line]).to eql(1)
        expect(nil_class[:fields].compact.size).to eq(1)
        expect(nil_class[:fields].fetch(:ancestors)).to eq(%i[NilClass Object])
        expect(populated_blocks(nil_class).keys).to contain_exactly(:constant_path, :body)
        expect(nil_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(nil_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:NilClass)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(nil_class, :body).size).to eq(1)

        expect(nil_class_scope[:kind]).to eq(:scope)
        expect(nil_class_scope[:line]).to eql(1)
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
        expect(children(nil_class_scope, :body).size).to eq(1)

        expect(x_method[:kind]).to eq(:method_definition)
        expect(x_method[:line]).to eql(2)
        expect(x_method[:fields].compact.size).to eq(4)
        expect(x_method[:fields].fetch(:name)).to eq(:x=)
        expect(x_method[:fields].fetch(:kind)).to eq(:def)
        expect(x_method[:fields].fetch(:forwarding)).to be(false)
        expect(x_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(x_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(x_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(x_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(2)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(x_method[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method, :body).size).to eq(1)

        expect(x_method_scope[:kind]).to eq(:scope)
        expect(x_method_scope[:line]).to eql(2)
        expect(x_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(x_method_scope).keys).to contain_exactly(:variables, :body)
        expect(x_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(x_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(variable_definition_node2)).to be_empty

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
        expect(x_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(3)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(integer_class[:kind]).to eq(:class)
        expect(integer_class[:line]).to eql(6)
        expect(integer_class[:fields].compact.size).to eq(1)
        expect(integer_class[:fields].fetch(:ancestors)).to eq(%i[Integer Object])
        expect(populated_blocks(integer_class).keys).to contain_exactly(:constant_path, :body)
        expect(integer_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(integer_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(6)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Integer)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(integer_class, :body).size).to eq(1)

        expect(integer_class_scope[:kind]).to eq(:scope)
        expect(integer_class_scope[:line]).to eql(6)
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

        expect(x_method2[:kind]).to eq(:method_definition)
        expect(x_method2[:line]).to eql(7)
        expect(x_method2[:fields].compact.size).to eq(4)
        expect(x_method2[:fields].fetch(:name)).to eq(:x=)
        expect(x_method2[:fields].fetch(:kind)).to eq(:def)
        expect(x_method2[:fields].fetch(:forwarding)).to be(false)
        expect(x_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(x_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(x_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(x_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(7)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(v_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(x_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method2, :body).size).to eq(1)

        expect(x_method2_scope[:kind]).to eq(:scope)
        expect(x_method2_scope[:line]).to eql(7)
        expect(x_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(x_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(x_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(x_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(v_definition2[:kind]).to eq(:variable_definition)
        expect(v_definition2[:line]).to be_nil
        expect(v_definition2[:fields].compact.size).to eq(2)
        expect(v_definition2[:fields].fetch(:name)).to eq(:v)
        expect(v_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(v_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value2)).to be_empty
        expect(x_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(8)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(v_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(10)
        expect(operator_method[:fields].compact.size).to eq(4)
        expect(operator_method[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_method[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(2)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(10)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(10)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(v_definition3.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(10)
        expect(operator_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(i_definition[:kind]).to eq(:variable_definition)
        expect(i_definition[:line]).to be_nil
        expect(i_definition[:fields].compact.size).to eq(2)
        expect(i_definition[:fields].fetch(:name)).to eq(:i)
        expect(i_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition)).to be_empty

        expect(v_definition3[:kind]).to eq(:variable_definition)
        expect(v_definition3[:line]).to be_nil
        expect(v_definition3[:fields].compact.size).to eq(2)
        expect(v_definition3[:fields].fetch(:name)).to eq(:v)
        expect(v_definition3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(v_definition3)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty
        expect(operator_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(11)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(v_definition3.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(14)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(14)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(14)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(15)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(15)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(15)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(15)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(15)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(15)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(x_call[:kind]).to eq(:call)
        expect(x_call[:line]).to eql(16)
        expect(x_call[:fields].compact.size).to eq(7)
        expect(x_call[:fields].fetch(:name)).to eq(:x=)
        expect(x_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(x_call[:fields].fetch(:forwarding)).to be(false)
        expect(x_call[:fields].fetch(:attribute_write)).to be(true)
        expect(x_call[:fields].fetch(:callee)).to eql(x_method2.fetch(:id))
        expect(x_call[:fields].fetch(:nil_callee)).to eql(x_method.fetch(:id))
        expect(x_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_call).keys).to contain_exactly(:receiver, :arguments)
        expect(x_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(x_call, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(16)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(x_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(x_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(16)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(v_definition2.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(16)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(17)
        expect(operator_call[:fields].compact.size).to eq(7)
        expect(operator_call[:fields].fetch(:nil_failure_class)).to eq(:NoMethodError)
        expect(operator_call[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(true)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(17)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(2)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(17)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(17)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(17)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(v_definition3.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(17)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node4)).to be_empty
      end
    end

    context "with assignments to an attribute and to an index of native methods with arguments that may be nil" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :x=, function: :set_x, returns: Int, parameters: { v: Int }
          Primitive.native_def :[]=, function: :store, returns: Int, parameters: { i: Int, v: Int }
        end
        t = true
        a = (t ? 1 : nil)
        c = 1
        c.x = a
        c[a] = a
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:x_method) { children(integer_class_scope, :body).fetch(0) }
      let(:x_method_scope) { children(x_method, :body).fetch(0) }
      let(:return_value) { children(x_method_scope, :variables).fetch(2) }
      let(:v_definition) { children(x_method_scope, :variables).fetch(1) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(1) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value2) { children(operator_method_scope, :variables).fetch(3) }
      let(:i_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:v_definition2) { children(operator_method_scope, :variables).fetch(2) }
      let(:t_definition) { variable_definitions.fetch(1) }
      let(:a_definition) { variable_definitions.fetch(2) }
      let(:c_definition) { variable_definitions.fetch(3) }
      let(:write_t) { statements.fetch(1) }
      let(:write_a) { statements.fetch(2) }
      let(:write_c) { statements.fetch(3) }
      let(:x_call) { statements.fetch(4) }
      let(:operator_call) { statements.fetch(5) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(x_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(x_method_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(operator_method, :positional_parameters).fetch(0) }
      let(:parameter_node3) { children(operator_method, :positional_parameters).fetch(1) }
      let(:variable_definition_node3) { children(operator_method_scope, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_a, :target).fetch(0) }
      let(:if_node) { children(write_a, :value).fetch(0) }
      let(:local_variable_read_node) { children(if_node, :predicate).fetch(0) }
      let(:integer_node) { children(if_node, :statements).fetch(0) }
      let(:nil_node) { children(if_node, :subsequent).fetch(0) }
      let(:local_variable_target_node3) { children(write_c, :target).fetch(0) }
      let(:integer_node2) { children(write_c, :value).fetch(0) }
      let(:local_variable_read_node2) { children(x_call, :receiver).fetch(0) }
      let(:argument_node) { children(x_call, :arguments).fetch(0) }
      let(:local_variable_read_node3) { children(argument_node, :value).fetch(0) }
      let(:nil_argument_path_node) { children(x_call, :nil_argument_paths).fetch(0) }
      let(:local_variable_read_node4) { children(operator_call, :receiver).fetch(0) }
      let(:nil_argument_path_node2) { children(operator_call, :nil_argument_paths).fetch(0) }
      let(:nil_argument_path_node3) { children(operator_call, :nil_argument_paths).fetch(1) }
      let(:nil_argument_path_node4) { children(operator_call, :nil_argument_paths).fetch(2) }
      let(:argument_node2) { children(operator_call, :arguments).fetch(0) }
      let(:local_variable_read_node5) { children(argument_node2, :value).fetch(0) }
      let(:argument_node3) { children(operator_call, :arguments).fetch(1) }
      let(:local_variable_read_node6) { children(argument_node3, :value).fetch(0) }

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

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(c_definition)).to be_empty
        expect(statements.size).to eq(6)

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

        expect(x_method[:kind]).to eq(:method_definition)
        expect(x_method[:line]).to eql(2)
        expect(x_method[:fields].compact.size).to eq(5)
        expect(x_method[:fields].fetch(:name)).to eq(:x=)
        expect(x_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(x_method[:fields].fetch(:function)).to eq(:set_x)
        expect(x_method[:fields].fetch(:forwarding)).to be(false)
        expect(x_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(x_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(x_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(x_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(2)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(x_method[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method, :body).size).to eq(1)

        expect(x_method_scope[:kind]).to eq(:scope)
        expect(x_method_scope[:line]).to eql(2)
        expect(x_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(x_method_scope).keys).to contain_exactly(:variables)
        expect(x_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(x_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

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

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(3)
        expect(operator_method[:fields].compact.size).to eq(5)
        expect(operator_method[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method[:fields].fetch(:function)).to eq(:store)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(2)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(3)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(3)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(v_definition2.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(3)
        expect(operator_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables)
        expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(1)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(i_definition[:kind]).to eq(:variable_definition)
        expect(i_definition[:line]).to be_nil
        expect(i_definition[:fields].compact.size).to eq(2)
        expect(i_definition[:fields].fetch(:name)).to eq(:i)
        expect(i_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition)).to be_empty

        expect(v_definition2[:kind]).to eq(:variable_definition)
        expect(v_definition2[:line]).to be_nil
        expect(v_definition2[:fields].compact.size).to eq(2)
        expect(v_definition2[:fields].fetch(:name)).to eq(:v)
        expect(v_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(v_definition2)).to be_empty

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

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(7)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(7)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(7)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(x_call[:kind]).to eq(:call)
        expect(x_call[:line]).to eql(8)
        expect(x_call[:fields].compact.size).to eq(6)
        expect(x_call[:fields].fetch(:name)).to eq(:x=)
        expect(x_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(x_call[:fields].fetch(:forwarding)).to be(false)
        expect(x_call[:fields].fetch(:attribute_write)).to be(true)
        expect(x_call[:fields].fetch(:callee)).to eql(x_method.fetch(:id))
        expect(x_call[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(x_call).keys).to contain_exactly(:receiver, :arguments, :nil_argument_paths)
        expect(x_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(x_call, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(8)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(x_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(x_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(8)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(8)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(x_call[:blocks][:nil_argument_paths][:reachable]).to be_nil
        expect(children(x_call, :nil_argument_paths).size).to eq(1)

        expect(nil_argument_path_node[:kind]).to eq(:nil_argument_path)
        expect(nil_argument_path_node[:line]).to eql(8)
        expect(nil_argument_path_node[:fields].compact.size).to eq(1)
        expect(nil_argument_path_node[:fields].fetch(:nil_arguments)).to match([eql(0)])
        expect(populated_blocks(nil_argument_path_node)).to be_empty

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(9)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(true)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :nil_argument_paths, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(9)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(operator_call[:blocks][:nil_argument_paths][:reachable]).to be_nil
        expect(children(operator_call, :nil_argument_paths).size).to eq(3)

        expect(nil_argument_path_node2[:kind]).to eq(:nil_argument_path)
        expect(nil_argument_path_node2[:line]).to eql(9)
        expect(nil_argument_path_node2[:fields].compact.size).to eq(1)
        expect(nil_argument_path_node2[:fields].fetch(:nil_arguments)).to match([eql(0)])
        expect(populated_blocks(nil_argument_path_node2)).to be_empty

        expect(nil_argument_path_node3[:kind]).to eq(:nil_argument_path)
        expect(nil_argument_path_node3[:line]).to eql(9)
        expect(nil_argument_path_node3[:fields].compact.size).to eq(1)
        expect(nil_argument_path_node3[:fields].fetch(:nil_arguments)).to match([eql(1)])
        expect(populated_blocks(nil_argument_path_node3)).to be_empty

        expect(nil_argument_path_node4[:kind]).to eq(:nil_argument_path)
        expect(nil_argument_path_node4[:line]).to eql(9)
        expect(nil_argument_path_node4[:fields].compact.size).to eq(1)
        expect(nil_argument_path_node4[:fields].fetch(:nil_arguments)).to match([eql(0), eql(1)])
        expect(populated_blocks(nil_argument_path_node4)).to be_empty
        expect(children(operator_call, :arguments).size).to eq(2)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(9)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(9)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node5)).to be_empty

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(9)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(v_definition2.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(9)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node6)).to be_empty
      end
    end

    context "with operator assignments whose current values and arguments may be nil" do
      let(:source) { <<~RUBY }
        class Integer
          def +(o) = o
          Primitive.native_def :-, function: :sub, returns: Int, parameters: { other: Int }
          def x = 1
          def x=(v)
            v
          end
        end
        t = true
        a = (t ? 1 : nil)
        c = 1
        c -= a
        a.x += 1
        r = (a += 1)
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value) { children(operator_method_scope, :variables).fetch(2) }
      let(:o_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:operator_method2) { children(integer_class_scope, :body).fetch(1) }
      let(:operator_method2_scope) { children(operator_method2, :body).fetch(0) }
      let(:return_value2) { children(operator_method2_scope, :variables).fetch(2) }
      let(:other_definition) { children(operator_method2_scope, :variables).fetch(1) }
      let(:x_method) { children(integer_class_scope, :body).fetch(2) }
      let(:x_method_scope) { children(x_method, :body).fetch(0) }
      let(:return_value3) { children(x_method_scope, :variables).fetch(1) }
      let(:x_method2) { children(integer_class_scope, :body).fetch(3) }
      let(:x_method2_scope) { children(x_method2, :body).fetch(0) }
      let(:return_value4) { children(x_method2_scope, :variables).fetch(2) }
      let(:v_definition) { children(x_method2_scope, :variables).fetch(1) }
      let(:t_definition) { variable_definitions.fetch(1) }
      let(:a_definition) { variable_definitions.fetch(2) }
      let(:c_definition) { variable_definitions.fetch(3) }
      let(:return_value5) { variable_definitions.fetch(5) }
      let(:r_definition) { variable_definitions.fetch(4) }
      let(:write_t) { statements.fetch(1) }
      let(:write_a) { statements.fetch(2) }
      let(:write_c) { statements.fetch(3) }
      let(:write_c2) { statements.fetch(4) }
      let(:operator_call) { children(write_c2, :value).fetch(0) }
      let(:statements_node) { statements.fetch(5) }
      let(:write_return_value) { children(statements_node, :body).fetch(0) }
      let(:x_call) { children(statements_node, :body).fetch(1) }
      let(:argument_node) { children(x_call, :arguments).fetch(0) }
      let(:operator_call2) { children(argument_node, :value).fetch(0) }
      let(:write_r) { statements.fetch(6) }
      let(:write_a2) { children(write_r, :value).fetch(0) }
      let(:operator_call3) { children(write_a2, :value).fetch(0) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(operator_method_scope, :body).fetch(0) }
      let(:parameter_node2) { children(operator_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(operator_method2_scope, :variables).fetch(0) }
      let(:variable_definition_node4) { children(x_method_scope, :variables).fetch(0) }
      let(:integer_node) { children(x_method_scope, :body).fetch(0) }
      let(:parameter_node3) { children(x_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node5) { children(x_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(x_method2_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_a, :target).fetch(0) }
      let(:if_node) { children(write_a, :value).fetch(0) }
      let(:local_variable_read_node3) { children(if_node, :predicate).fetch(0) }
      let(:integer_node2) { children(if_node, :statements).fetch(0) }
      let(:nil_node) { children(if_node, :subsequent).fetch(0) }
      let(:local_variable_target_node3) { children(write_c, :target).fetch(0) }
      let(:integer_node3) { children(write_c, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_c2, :target).fetch(0) }
      let(:local_variable_read_node4) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node2) { children(operator_call, :arguments).fetch(0) }
      let(:local_variable_read_node5) { children(argument_node2, :value).fetch(0) }
      let(:nil_argument_path_node) { children(operator_call, :nil_argument_paths).fetch(0) }
      let(:local_variable_target_node5) { children(write_return_value, :target).fetch(0) }
      let(:local_variable_read_node6) { children(write_return_value, :value).fetch(0) }
      let(:local_variable_read_node7) { children(x_call, :receiver).fetch(0) }
      let(:argument_node3) { children(operator_call2, :arguments).fetch(0) }
      let(:integer_node4) { children(argument_node3, :value).fetch(0) }
      let(:call_node) { children(operator_call2, :receiver).fetch(0) }
      let(:local_variable_read_node8) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_target_node6) { children(write_r, :target).fetch(0) }
      let(:local_variable_target_node7) { children(write_a2, :target).fetch(0) }
      let(:local_variable_read_node9) { children(operator_call3, :receiver).fetch(0) }
      let(:argument_node4) { children(operator_call3, :arguments).fetch(0) }
      let(:integer_node5) { children(argument_node4, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(6)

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

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(c_definition)).to be_empty

        expect(r_definition[:kind]).to eq(:variable_definition)
        expect(r_definition[:line]).to be_nil
        expect(r_definition[:fields].compact.size).to eq(2)
        expect(r_definition[:fields].fetch(:name)).to eq(:r)
        expect(r_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(r_definition)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value5)).to be_empty
        expect(statements.size).to eq(7)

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
        expect(children(integer_class_scope, :body).size).to eq(4)

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(2)
        expect(operator_method[:fields].compact.size).to eq(4)
        expect(operator_method[:fields].fetch(:name)).to eq(:+)
        expect(operator_method[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(2)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(o_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(2)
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
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(o_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(operator_method2[:kind]).to eq(:method_definition)
        expect(operator_method2[:line]).to eql(3)
        expect(operator_method2[:fields].compact.size).to eq(5)
        expect(operator_method2[:fields].fetch(:name)).to eq(:-)
        expect(operator_method2[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method2[:fields].fetch(:function)).to eq(:sub)
        expect(operator_method2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(operator_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(3)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(operator_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method2, :body).size).to eq(1)

        expect(operator_method2_scope[:kind]).to eq(:scope)
        expect(operator_method2_scope[:line]).to eql(3)
        expect(operator_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method2_scope).keys).to contain_exactly(:variables)
        expect(operator_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method2_scope, :variables).size).to eq(3)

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

        expect(x_method[:kind]).to eq(:method_definition)
        expect(x_method[:line]).to eql(4)
        expect(x_method[:fields].compact.size).to eq(4)
        expect(x_method[:fields].fetch(:name)).to eq(:x)
        expect(x_method[:fields].fetch(:kind)).to eq(:def)
        expect(x_method[:fields].fetch(:forwarding)).to be(false)
        expect(x_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(x_method).keys).to contain_exactly(:body)
        expect(x_method[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method, :body).size).to eq(1)

        expect(x_method_scope[:kind]).to eq(:scope)
        expect(x_method_scope[:line]).to eql(4)
        expect(x_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(x_method_scope).keys).to contain_exactly(:variables, :body)
        expect(x_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(x_method_scope, :variables).size).to eq(2)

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
        expect(x_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(4)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(x_method2[:kind]).to eq(:method_definition)
        expect(x_method2[:line]).to eql(5)
        expect(x_method2[:fields].compact.size).to eq(4)
        expect(x_method2[:fields].fetch(:name)).to eq(:x=)
        expect(x_method2[:fields].fetch(:kind)).to eq(:def)
        expect(x_method2[:fields].fetch(:forwarding)).to be(false)
        expect(x_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(x_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(x_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(x_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(5)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(x_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method2, :body).size).to eq(1)

        expect(x_method2_scope[:kind]).to eq(:scope)
        expect(x_method2_scope[:line]).to eql(5)
        expect(x_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(x_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(x_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(x_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(v_definition)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value4)).to be_empty
        expect(x_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(6)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(9)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(9)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(9)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(10)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(10)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(10)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(10)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(10)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(10)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(11)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(11)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(11)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(write_c2[:kind]).to eq(:write)
        expect(write_c2[:line]).to eql(12)
        expect(write_c2[:fields].compact).to be_empty
        expect(populated_blocks(write_c2).keys).to contain_exactly(:target, :value)
        expect(write_c2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c2, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(12)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_c2, :value).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(12)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:-)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method2.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments, :nil_argument_paths)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(12)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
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

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(12)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(operator_call[:blocks][:nil_argument_paths][:reachable]).to be_nil
        expect(children(operator_call, :nil_argument_paths).size).to eq(1)

        expect(nil_argument_path_node[:kind]).to eq(:nil_argument_path)
        expect(nil_argument_path_node[:line]).to eql(12)
        expect(nil_argument_path_node[:fields].compact.size).to eq(1)
        expect(nil_argument_path_node[:fields].fetch(:nil_arguments)).to match([eql(0)])
        expect(populated_blocks(nil_argument_path_node)).to be_empty

        expect(statements_node[:kind]).to eq(:statements)
        expect(statements_node[:line]).to eql(13)
        expect(statements_node[:fields].compact.size).to eq(1)
        expect(statements_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(statements_node).keys).to contain_exactly(:body)
        expect(children(statements_node, :body).size).to eq(2)

        expect(write_return_value[:kind]).to eq(:write)
        expect(write_return_value[:line]).to eql(13)
        expect(write_return_value[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value).keys).to contain_exactly(:target, :value)
        expect(write_return_value[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(13)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_return_value[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value, :value).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(13)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node6)).to be_empty

        expect(x_call[:kind]).to eq(:call)
        expect(x_call[:line]).to eql(13)
        expect(x_call[:fields].compact.size).to eq(7)
        expect(x_call[:fields].fetch(:nil_failure_class)).to eq(:NoMethodError)
        expect(x_call[:fields].fetch(:name)).to eq(:x=)
        expect(x_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(x_call[:fields].fetch(:forwarding)).to be(false)
        expect(x_call[:fields].fetch(:attribute_write)).to be(true)
        expect(x_call[:fields].fetch(:callee)).to eql(x_method2.fetch(:id))
        expect(x_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_call).keys).to contain_exactly(:receiver, :arguments)
        expect(x_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(x_call, :receiver).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(13)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(children(x_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(13)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(children(argument_node, :value).size).to eq(1)

        expect(operator_call2[:kind]).to eq(:call)
        expect(operator_call2[:line]).to eql(13)
        expect(operator_call2[:fields].compact.size).to eq(6)
        expect(operator_call2[:fields].fetch(:name)).to eq(:+)
        expect(operator_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call2[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call2).keys).to contain_exactly(:arguments, :receiver)
        expect(operator_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call2, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(13)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(o_definition.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(13)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node4)).to be_empty
        expect(children(operator_call2, :receiver).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(13)
        expect(call_node[:fields].compact.size).to eq(7)
        expect(call_node[:fields].fetch(:nil_failure_class)).to eq(:NoMethodError)
        expect(call_node[:fields].fetch(:name)).to eq(:x)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(x_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(13)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node8)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(14)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(14)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(children(write_r, :value).size).to eq(1)

        expect(write_a2[:kind]).to eq(:write)
        expect(write_a2[:line]).to eql(14)
        expect(write_a2[:fields].compact).to be_empty
        expect(populated_blocks(write_a2).keys).to contain_exactly(:target, :value)
        expect(write_a2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a2, :target).size).to eq(1)

        expect(local_variable_target_node7[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node7[:line]).to eql(14)
        expect(local_variable_target_node7[:fields].compact.size).to eq(1)
        expect(local_variable_target_node7[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node7)).to be_empty
        expect(children(write_a2, :value).size).to eq(1)

        expect(operator_call3[:kind]).to eq(:call)
        expect(operator_call3[:line]).to eql(14)
        expect(operator_call3[:fields].compact.size).to eq(7)
        expect(operator_call3[:fields].fetch(:nil_failure_class)).to eq(:NoMethodError)
        expect(operator_call3[:fields].fetch(:name)).to eq(:+)
        expect(operator_call3[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call3[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call3[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call3[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call3).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call3, :receiver).size).to eq(1)

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(14)
        expect(local_variable_read_node9[:fields].compact.size).to eq(2)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node9[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node9)).to be_empty
        expect(operator_call3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call3, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(14)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(o_definition.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(14)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty
      end
    end

    context "with an operator assignment to an attribute" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
          Primitive.native_def :+, function: :add_float, returns: Float, parameters: { other: Float }
          def x = 1
          def x=(v)
            v
          end
        end
        r = (2.x += 1.5)
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value) { children(operator_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:operator_method2) { children(integer_class_scope, :body).fetch(1) }
      let(:operator_method2_scope) { children(operator_method2, :body).fetch(0) }
      let(:return_value2) { children(operator_method2_scope, :variables).fetch(2) }
      let(:other_definition2) { children(operator_method2_scope, :variables).fetch(1) }
      let(:x_method) { children(integer_class_scope, :body).fetch(2) }
      let(:x_method_scope) { children(x_method, :body).fetch(0) }
      let(:return_value3) { children(x_method_scope, :variables).fetch(1) }
      let(:x_method2) { children(integer_class_scope, :body).fetch(3) }
      let(:x_method2_scope) { children(x_method2, :body).fetch(0) }
      let(:return_value4) { children(x_method2_scope, :variables).fetch(2) }
      let(:v_definition) { children(x_method2_scope, :variables).fetch(1) }
      let(:r_definition) { variable_definitions.fetch(1) }
      let(:return_value5) { variable_definitions.fetch(2) }
      let(:write_r) { statements.fetch(1) }
      let(:statements_node) { children(write_r, :value).fetch(0) }
      let(:write_return_value) { children(statements_node, :body).fetch(0) }
      let(:x_call) { children(statements_node, :body).fetch(1) }
      let(:argument_node) { children(x_call, :arguments).fetch(0) }
      let(:operator_call) { children(argument_node, :value).fetch(0) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(operator_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(operator_method2_scope, :variables).fetch(0) }
      let(:variable_definition_node4) { children(x_method_scope, :variables).fetch(0) }
      let(:integer_node) { children(x_method_scope, :body).fetch(0) }
      let(:parameter_node3) { children(x_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node5) { children(x_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(x_method2_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_r, :target).fetch(0) }
      let(:local_variable_target_node2) { children(write_return_value, :target).fetch(0) }
      let(:integer_node2) { children(write_return_value, :value).fetch(0) }
      let(:local_variable_read_node2) { children(x_call, :receiver).fetch(0) }
      let(:argument_node2) { children(operator_call, :arguments).fetch(0) }
      let(:float_node) { children(argument_node2, :value).fetch(0) }
      let(:call_node) { children(operator_call, :receiver).fetch(0) }
      let(:local_variable_read_node3) { children(call_node, :receiver).fetch(0) }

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
        expect(r_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(r_definition)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value5)).to be_empty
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
        expect(children(integer_class_scope, :body).size).to eq(4)

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(2)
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
        expect(parameter_node[:line]).to eql(2)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(2)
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
        expect(operator_method2[:line]).to eql(3)
        expect(operator_method2[:fields].compact.size).to eq(5)
        expect(operator_method2[:fields].fetch(:name)).to eq(:+)
        expect(operator_method2[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method2[:fields].fetch(:function)).to eq(:add_float)
        expect(operator_method2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(operator_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(3)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(operator_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method2, :body).size).to eq(1)

        expect(operator_method2_scope[:kind]).to eq(:scope)
        expect(operator_method2_scope[:line]).to eql(3)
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

        expect(x_method[:kind]).to eq(:method_definition)
        expect(x_method[:line]).to eql(4)
        expect(x_method[:fields].compact.size).to eq(4)
        expect(x_method[:fields].fetch(:name)).to eq(:x)
        expect(x_method[:fields].fetch(:kind)).to eq(:def)
        expect(x_method[:fields].fetch(:forwarding)).to be(false)
        expect(x_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(x_method).keys).to contain_exactly(:body)
        expect(x_method[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method, :body).size).to eq(1)

        expect(x_method_scope[:kind]).to eq(:scope)
        expect(x_method_scope[:line]).to eql(4)
        expect(x_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(x_method_scope).keys).to contain_exactly(:variables, :body)
        expect(x_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(x_method_scope, :variables).size).to eq(2)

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
        expect(x_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(4)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(x_method2[:kind]).to eq(:method_definition)
        expect(x_method2[:line]).to eql(5)
        expect(x_method2[:fields].compact.size).to eq(4)
        expect(x_method2[:fields].fetch(:name)).to eq(:x=)
        expect(x_method2[:fields].fetch(:kind)).to eq(:def)
        expect(x_method2[:fields].fetch(:forwarding)).to be(false)
        expect(x_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(x_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(x_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(x_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(5)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(x_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method2, :body).size).to eq(1)

        expect(x_method2_scope[:kind]).to eq(:scope)
        expect(x_method2_scope[:line]).to eql(5)
        expect(x_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(x_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(x_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(x_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(v_definition)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value4)).to be_empty
        expect(x_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Float)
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
        expect(children(write_r, :value).size).to eq(1)

        expect(statements_node[:kind]).to eq(:statements)
        expect(statements_node[:line]).to eql(9)
        expect(statements_node[:fields].compact.size).to eq(1)
        expect(statements_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(statements_node).keys).to contain_exactly(:body)
        expect(children(statements_node, :body).size).to eq(2)

        expect(write_return_value[:kind]).to eq(:write)
        expect(write_return_value[:line]).to eql(9)
        expect(write_return_value[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value).keys).to contain_exactly(:target, :value)
        expect(write_return_value[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(9)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_return_value[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(9)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(x_call[:kind]).to eq(:call)
        expect(x_call[:line]).to eql(9)
        expect(x_call[:fields].compact.size).to eq(6)
        expect(x_call[:fields].fetch(:name)).to eq(:x=)
        expect(x_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(x_call[:fields].fetch(:forwarding)).to be(false)
        expect(x_call[:fields].fetch(:attribute_write)).to be(true)
        expect(x_call[:fields].fetch(:callee)).to eql(x_method2.fetch(:id))
        expect(x_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(x_call).keys).to contain_exactly(:receiver, :arguments)
        expect(x_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(x_call, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(9)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(children(x_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(9)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(children(argument_node, :value).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(9)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:+)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method2.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:arguments, :receiver)
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(9)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(9)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(9)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:x)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(x_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(9)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
      end
    end

    context "with an operator assignment to an index" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
          Primitive.native_def :+, function: :add_float, returns: Float, parameters: { other: Float }
          def [](i) = i
          def []=(i, v)
            v
          end
        end
        r = (2[1] += 2)
      RUBY

      let(:integer_class) { statements.fetch(0) }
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
      let(:i_definition) { children(operator_method3_scope, :variables).fetch(1) }
      let(:operator_method4) { children(integer_class_scope, :body).fetch(3) }
      let(:operator_method4_scope) { children(operator_method4, :body).fetch(0) }
      let(:return_value4) { children(operator_method4_scope, :variables).fetch(3) }
      let(:i_definition2) { children(operator_method4_scope, :variables).fetch(1) }
      let(:v_definition) { children(operator_method4_scope, :variables).fetch(2) }
      let(:r_definition) { variable_definitions.fetch(1) }
      let(:return_value5) { variable_definitions.fetch(2) }
      let(:return_value6) { variable_definitions.fetch(3) }
      let(:write_r) { statements.fetch(1) }
      let(:statements_node) { children(write_r, :value).fetch(0) }
      let(:write_return_value) { children(statements_node, :body).fetch(0) }
      let(:write_return_value2) { children(statements_node, :body).fetch(1) }
      let(:operator_call) { children(statements_node, :body).fetch(2) }
      let(:argument_node) { children(operator_call, :arguments).fetch(0) }
      let(:argument_node2) { children(operator_call, :arguments).fetch(1) }
      let(:operator_call2) { children(argument_node2, :value).fetch(0) }
      let(:operator_call3) { children(operator_call2, :receiver).fetch(0) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(operator_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(operator_method2_scope, :variables).fetch(0) }
      let(:parameter_node3) { children(operator_method3, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(operator_method3_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(operator_method3_scope, :body).fetch(0) }
      let(:parameter_node4) { children(operator_method4, :positional_parameters).fetch(0) }
      let(:parameter_node5) { children(operator_method4, :positional_parameters).fetch(1) }
      let(:variable_definition_node5) { children(operator_method4_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(operator_method4_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_r, :target).fetch(0) }
      let(:local_variable_target_node2) { children(write_return_value, :target).fetch(0) }
      let(:integer_node) { children(write_return_value, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_return_value2, :target).fetch(0) }
      let(:integer_node2) { children(write_return_value2, :value).fetch(0) }
      let(:local_variable_read_node3) { children(operator_call, :receiver).fetch(0) }
      let(:local_variable_read_node4) { children(argument_node, :value).fetch(0) }
      let(:argument_node3) { children(operator_call2, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node3, :value).fetch(0) }
      let(:local_variable_read_node5) { children(operator_call3, :receiver).fetch(0) }
      let(:argument_node4) { children(operator_call3, :arguments).fetch(0) }
      let(:local_variable_read_node6) { children(argument_node4, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(4)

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
        expect(children(integer_class_scope, :body).size).to eq(4)

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(2)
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
        expect(parameter_node[:line]).to eql(2)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(2)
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
        expect(operator_method2[:line]).to eql(3)
        expect(operator_method2[:fields].compact.size).to eq(5)
        expect(operator_method2[:fields].fetch(:name)).to eq(:+)
        expect(operator_method2[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method2[:fields].fetch(:function)).to eq(:add_float)
        expect(operator_method2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(operator_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(3)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(operator_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method2, :body).size).to eq(1)

        expect(operator_method2_scope[:kind]).to eq(:scope)
        expect(operator_method2_scope[:line]).to eql(3)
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

        expect(operator_method3[:kind]).to eq(:method_definition)
        expect(operator_method3[:line]).to eql(4)
        expect(operator_method3[:fields].compact.size).to eq(4)
        expect(operator_method3[:fields].fetch(:name)).to eq(:[])
        expect(operator_method3[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method3[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method3[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(operator_method3).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method3, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(4)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(operator_method3[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method3, :body).size).to eq(1)

        expect(operator_method3_scope[:kind]).to eq(:scope)
        expect(operator_method3_scope[:line]).to eql(4)
        expect(operator_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method3_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(i_definition[:kind]).to eq(:variable_definition)
        expect(i_definition[:line]).to be_nil
        expect(i_definition[:fields].compact.size).to eq(2)
        expect(i_definition[:fields].fetch(:name)).to eq(:i)
        expect(i_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty
        expect(operator_method3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method3_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(4)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(operator_method4[:kind]).to eq(:method_definition)
        expect(operator_method4[:line]).to eql(5)
        expect(operator_method4[:fields].compact.size).to eq(4)
        expect(operator_method4[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_method4[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method4[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method4[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(operator_method4).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method4[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method4, :positional_parameters).size).to eq(2)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(5)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(i_definition2.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(5)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(operator_method4[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method4, :body).size).to eq(1)

        expect(operator_method4_scope[:kind]).to eq(:scope)
        expect(operator_method4_scope[:line]).to eql(5)
        expect(operator_method4_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method4_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method4_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method4_scope, :variables).size).to eq(4)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(i_definition2[:kind]).to eq(:variable_definition)
        expect(i_definition2[:line]).to be_nil
        expect(i_definition2[:fields].compact.size).to eq(2)
        expect(i_definition2[:fields].fetch(:name)).to eq(:i)
        expect(i_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition2)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(v_definition)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value4)).to be_empty
        expect(operator_method4_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method4_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(6)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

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
        expect(children(write_r, :value).size).to eq(1)

        expect(statements_node[:kind]).to eq(:statements)
        expect(statements_node[:line]).to eql(9)
        expect(statements_node[:fields].compact.size).to eq(1)
        expect(statements_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(statements_node).keys).to contain_exactly(:body)
        expect(children(statements_node, :body).size).to eq(3)

        expect(write_return_value[:kind]).to eq(:write)
        expect(write_return_value[:line]).to eql(9)
        expect(write_return_value[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value).keys).to contain_exactly(:target, :value)
        expect(write_return_value[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(9)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_return_value[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(9)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_return_value2[:kind]).to eq(:write)
        expect(write_return_value2[:line]).to eql(9)
        expect(write_return_value2[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value2).keys).to contain_exactly(:target, :value)
        expect(write_return_value2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value2, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(9)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_return_value2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(9)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(9)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(true)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method4.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(9)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(children(operator_call, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(9)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(i_definition2.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(9)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(9)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(children(argument_node2, :value).size).to eq(1)

        expect(operator_call2[:kind]).to eq(:call)
        expect(operator_call2[:line]).to eql(9)
        expect(operator_call2[:fields].compact.size).to eq(6)
        expect(operator_call2[:fields].fetch(:name)).to eq(:+)
        expect(operator_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call2[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call2).keys).to contain_exactly(:arguments, :receiver)
        expect(operator_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call2, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(9)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(9)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node3)).to be_empty
        expect(children(operator_call2, :receiver).size).to eq(1)

        expect(operator_call3[:kind]).to eq(:call)
        expect(operator_call3[:line]).to eql(9)
        expect(operator_call3[:fields].compact.size).to eq(6)
        expect(operator_call3[:fields].fetch(:name)).to eq(:[])
        expect(operator_call3[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call3[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call3[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call3[:fields].fetch(:callee)).to eql(operator_method3.fetch(:id))
        expect(operator_call3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call3).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call3, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(9)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(operator_call3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call3, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(9)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(9)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node6)).to be_empty
      end
    end

    context "with logical assignments to an attribute and to an index" do
      let(:source) { <<~RUBY }
        class Integer
          def x = nil
          def x=(v)
            v
          end
          def [](i) = i
          def []=(i, v)
            v
          end
        end
        2.x ||= 2.5
        2[1] &&= 3.5
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:x_method) { children(integer_class_scope, :body).fetch(0) }
      let(:x_method_scope) { children(x_method, :body).fetch(0) }
      let(:return_value) { children(x_method_scope, :variables).fetch(1) }
      let(:x_method2) { children(integer_class_scope, :body).fetch(1) }
      let(:x_method2_scope) { children(x_method2, :body).fetch(0) }
      let(:return_value2) { children(x_method2_scope, :variables).fetch(2) }
      let(:v_definition) { children(x_method2_scope, :variables).fetch(1) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(2) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value3) { children(operator_method_scope, :variables).fetch(2) }
      let(:i_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:operator_method2) { children(integer_class_scope, :body).fetch(3) }
      let(:operator_method2_scope) { children(operator_method2, :body).fetch(0) }
      let(:return_value4) { children(operator_method2_scope, :variables).fetch(3) }
      let(:i_definition2) { children(operator_method2_scope, :variables).fetch(1) }
      let(:v_definition2) { children(operator_method2_scope, :variables).fetch(2) }
      let(:return_value5) { variable_definitions.fetch(1) }
      let(:return_value6) { variable_definitions.fetch(2) }
      let(:return_value7) { variable_definitions.fetch(3) }
      let(:statements_node) { statements.fetch(1) }
      let(:write_return_value) { children(statements_node, :body).fetch(0) }
      let(:or_node) { children(statements_node, :body).fetch(1) }
      let(:x_call) { children(or_node, :right).fetch(0) }
      let(:statements_node2) { statements.fetch(2) }
      let(:write_return_value2) { children(statements_node2, :body).fetch(0) }
      let(:write_return_value3) { children(statements_node2, :body).fetch(1) }
      let(:and_node) { children(statements_node2, :body).fetch(2) }
      let(:operator_call) { children(and_node, :right).fetch(0) }
      let(:operator_call2) { children(and_node, :left).fetch(0) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(x_method_scope, :variables).fetch(0) }
      let(:nil_node) { children(x_method_scope, :body).fetch(0) }
      let(:parameter_node) { children(x_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(x_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(x_method2_scope, :body).fetch(0) }
      let(:parameter_node2) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(operator_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(operator_method_scope, :body).fetch(0) }
      let(:parameter_node3) { children(operator_method2, :positional_parameters).fetch(0) }
      let(:parameter_node4) { children(operator_method2, :positional_parameters).fetch(1) }
      let(:variable_definition_node5) { children(operator_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node3) { children(operator_method2_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_return_value, :target).fetch(0) }
      let(:integer_node) { children(write_return_value, :value).fetch(0) }
      let(:call_node) { children(or_node, :left).fetch(0) }
      let(:local_variable_read_node4) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_read_node5) { children(x_call, :receiver).fetch(0) }
      let(:argument_node) { children(x_call, :arguments).fetch(0) }
      let(:float_node) { children(argument_node, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_return_value2, :target).fetch(0) }
      let(:integer_node2) { children(write_return_value2, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_return_value3, :target).fetch(0) }
      let(:integer_node3) { children(write_return_value3, :value).fetch(0) }
      let(:local_variable_read_node6) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node2) { children(operator_call, :arguments).fetch(0) }
      let(:local_variable_read_node7) { children(argument_node2, :value).fetch(0) }
      let(:argument_node3) { children(operator_call, :arguments).fetch(1) }
      let(:float_node2) { children(argument_node3, :value).fetch(0) }
      let(:local_variable_read_node8) { children(operator_call2, :receiver).fetch(0) }
      let(:argument_node4) { children(operator_call2, :arguments).fetch(0) }
      let(:local_variable_read_node9) { children(argument_node4, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(4)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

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

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value7)).to be_empty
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
        expect(children(integer_class_scope, :body).size).to eq(4)

        expect(x_method[:kind]).to eq(:method_definition)
        expect(x_method[:line]).to eql(2)
        expect(x_method[:fields].compact.size).to eq(4)
        expect(x_method[:fields].fetch(:name)).to eq(:x)
        expect(x_method[:fields].fetch(:kind)).to eq(:def)
        expect(x_method[:fields].fetch(:forwarding)).to be(false)
        expect(x_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(x_method).keys).to contain_exactly(:body)
        expect(x_method[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method, :body).size).to eq(1)

        expect(x_method_scope[:kind]).to eq(:scope)
        expect(x_method_scope[:line]).to eql(2)
        expect(x_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(x_method_scope).keys).to contain_exactly(:variables, :body)
        expect(x_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(x_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value)).to be_empty
        expect(x_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method_scope, :body).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(2)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(x_method2[:kind]).to eq(:method_definition)
        expect(x_method2[:line]).to eql(3)
        expect(x_method2[:fields].compact.size).to eq(4)
        expect(x_method2[:fields].fetch(:name)).to eq(:x=)
        expect(x_method2[:fields].fetch(:kind)).to eq(:def)
        expect(x_method2[:fields].fetch(:forwarding)).to be(false)
        expect(x_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(x_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(x_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(x_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(3)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(x_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method2, :body).size).to eq(1)

        expect(x_method2_scope[:kind]).to eq(:scope)
        expect(x_method2_scope[:line]).to eql(3)
        expect(x_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(x_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(x_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(x_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(v_definition)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value2)).to be_empty
        expect(x_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(4)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(6)
        expect(operator_method[:fields].compact.size).to eq(4)
        expect(operator_method[:fields].fetch(:name)).to eq(:[])
        expect(operator_method[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(6)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(6)
        expect(operator_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(i_definition[:kind]).to eq(:variable_definition)
        expect(i_definition[:line]).to be_nil
        expect(i_definition[:fields].compact.size).to eq(2)
        expect(i_definition[:fields].fetch(:name)).to eq(:i)
        expect(i_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty
        expect(operator_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(6)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(operator_method2[:kind]).to eq(:method_definition)
        expect(operator_method2[:line]).to eql(7)
        expect(operator_method2[:fields].compact.size).to eq(4)
        expect(operator_method2[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_method2[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(operator_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method2, :positional_parameters).size).to eq(2)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(7)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(i_definition2.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(7)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(v_definition2.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(operator_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method2, :body).size).to eq(1)

        expect(operator_method2_scope[:kind]).to eq(:scope)
        expect(operator_method2_scope[:line]).to eql(7)
        expect(operator_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method2_scope, :variables).size).to eq(4)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(i_definition2[:kind]).to eq(:variable_definition)
        expect(i_definition2[:line]).to be_nil
        expect(i_definition2[:fields].compact.size).to eq(2)
        expect(i_definition2[:fields].fetch(:name)).to eq(:i)
        expect(i_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition2)).to be_empty

        expect(v_definition2[:kind]).to eq(:variable_definition)
        expect(v_definition2[:line]).to be_nil
        expect(v_definition2[:fields].compact.size).to eq(2)
        expect(v_definition2[:fields].fetch(:name)).to eq(:v)
        expect(v_definition2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(v_definition2)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value4)).to be_empty
        expect(operator_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(8)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(v_definition2.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(statements_node[:kind]).to eq(:statements)
        expect(statements_node[:line]).to eql(11)
        expect(statements_node[:fields].compact.size).to eq(1)
        expect(statements_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(statements_node).keys).to contain_exactly(:body)
        expect(children(statements_node, :body).size).to eq(2)

        expect(write_return_value[:kind]).to eq(:write)
        expect(write_return_value[:line]).to eql(11)
        expect(write_return_value[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value).keys).to contain_exactly(:target, :value)
        expect(write_return_value[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(11)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_return_value[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(11)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node)).to be_empty

        expect(or_node[:kind]).to eq(:or)
        expect(or_node[:line]).to eql(11)
        expect(or_node[:fields].compact.size).to eq(1)
        expect(or_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(or_node).keys).to contain_exactly(:left, :right)
        expect(or_node[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node, :left).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(11)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:x)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(x_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(11)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(or_node[:blocks][:right][:reachable]).to be(true)
        expect(children(or_node, :right).size).to eq(1)

        expect(x_call[:kind]).to eq(:call)
        expect(x_call[:line]).to eql(11)
        expect(x_call[:fields].compact.size).to eq(6)
        expect(x_call[:fields].fetch(:name)).to eq(:x=)
        expect(x_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(x_call[:fields].fetch(:forwarding)).to be(false)
        expect(x_call[:fields].fetch(:attribute_write)).to be(true)
        expect(x_call[:fields].fetch(:callee)).to eql(x_method2.fetch(:id))
        expect(x_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(x_call).keys).to contain_exactly(:receiver, :arguments)
        expect(x_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(x_call, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(11)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(x_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(x_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(11)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(11)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(statements_node2[:kind]).to eq(:statements)
        expect(statements_node2[:line]).to eql(12)
        expect(statements_node2[:fields].compact.size).to eq(1)
        expect(statements_node2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(statements_node2).keys).to contain_exactly(:body)
        expect(children(statements_node2, :body).size).to eq(3)

        expect(write_return_value2[:kind]).to eq(:write)
        expect(write_return_value2[:line]).to eql(12)
        expect(write_return_value2[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value2).keys).to contain_exactly(:target, :value)
        expect(write_return_value2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value2, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(12)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_return_value2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(12)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(write_return_value3[:kind]).to eq(:write)
        expect(write_return_value3[:line]).to eql(12)
        expect(write_return_value3[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value3).keys).to contain_exactly(:target, :value)
        expect(write_return_value3[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value3, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(12)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_return_value3[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(12)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(and_node[:kind]).to eq(:and)
        expect(and_node[:line]).to eql(12)
        expect(and_node[:fields].compact.size).to eq(1)
        expect(and_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(and_node).keys).to contain_exactly(:right, :left)
        expect(and_node[:blocks][:right][:reachable]).to be(true)
        expect(children(and_node, :right).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(12)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(true)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method2.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(12)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(2)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(12)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(i_definition2.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(12)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node7)).to be_empty

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(12)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(v_definition2.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(float_node2[:kind]).to eq(:float)
        expect(float_node2[:line]).to eql(12)
        expect(float_node2[:fields].compact.size).to eq(1)
        expect(float_node2[:fields].fetch(:value)).to eq("3.5")
        expect(populated_blocks(float_node2)).to be_empty
        expect(children(and_node, :left).size).to eq(1)

        expect(operator_call2[:kind]).to eq(:call)
        expect(operator_call2[:line]).to eql(12)
        expect(operator_call2[:fields].compact.size).to eq(6)
        expect(operator_call2[:fields].fetch(:name)).to eq(:[])
        expect(operator_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call2[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(12)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node8)).to be_empty
        expect(operator_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call2, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(12)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(12)
        expect(local_variable_read_node9[:fields].compact.size).to eq(2)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
        expect(local_variable_read_node9[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node9)).to be_empty
      end
    end

    context "with a logical assignment to an index of a receiver that may be nil" do
      let(:source) { <<~RUBY }
        class Integer
          def [](i) = i
          def []=(i, v)
            v
          end
        end
        t = true
        a = (t ? 1 : nil)
        s = (a[0] ||= 4)
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value) { children(operator_method_scope, :variables).fetch(2) }
      let(:i_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:operator_method2) { children(integer_class_scope, :body).fetch(1) }
      let(:operator_method2_scope) { children(operator_method2, :body).fetch(0) }
      let(:return_value2) { children(operator_method2_scope, :variables).fetch(3) }
      let(:i_definition2) { children(operator_method2_scope, :variables).fetch(1) }
      let(:v_definition) { children(operator_method2_scope, :variables).fetch(2) }
      let(:t_definition) { variable_definitions.fetch(1) }
      let(:a_definition) { variable_definitions.fetch(2) }
      let(:s_definition) { variable_definitions.fetch(3) }
      let(:return_value3) { variable_definitions.fetch(4) }
      let(:return_value4) { variable_definitions.fetch(5) }
      let(:write_t) { statements.fetch(1) }
      let(:write_a) { statements.fetch(2) }
      let(:write_s) { statements.fetch(3) }
      let(:statements_node) { children(write_s, :value).fetch(0) }
      let(:write_return_value) { children(statements_node, :body).fetch(0) }
      let(:write_return_value2) { children(statements_node, :body).fetch(1) }
      let(:or_node) { children(statements_node, :body).fetch(2) }
      let(:operator_call) { children(or_node, :right).fetch(0) }
      let(:operator_call2) { children(or_node, :left).fetch(0) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(operator_method_scope, :body).fetch(0) }
      let(:parameter_node2) { children(operator_method2, :positional_parameters).fetch(0) }
      let(:parameter_node3) { children(operator_method2, :positional_parameters).fetch(1) }
      let(:variable_definition_node3) { children(operator_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(operator_method2_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_a, :target).fetch(0) }
      let(:if_node) { children(write_a, :value).fetch(0) }
      let(:local_variable_read_node3) { children(if_node, :predicate).fetch(0) }
      let(:integer_node) { children(if_node, :statements).fetch(0) }
      let(:nil_node) { children(if_node, :subsequent).fetch(0) }
      let(:local_variable_target_node3) { children(write_s, :target).fetch(0) }
      let(:local_variable_target_node4) { children(write_return_value, :target).fetch(0) }
      let(:local_variable_read_node4) { children(write_return_value, :value).fetch(0) }
      let(:local_variable_target_node5) { children(write_return_value2, :target).fetch(0) }
      let(:integer_node2) { children(write_return_value2, :value).fetch(0) }
      let(:local_variable_read_node5) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node) { children(operator_call, :arguments).fetch(0) }
      let(:local_variable_read_node6) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(operator_call, :arguments).fetch(1) }
      let(:integer_node3) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_read_node7) { children(operator_call2, :receiver).fetch(0) }
      let(:argument_node3) { children(operator_call2, :arguments).fetch(0) }
      let(:local_variable_read_node8) { children(argument_node3, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(6)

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

        expect(s_definition[:kind]).to eq(:variable_definition)
        expect(s_definition[:line]).to be_nil
        expect(s_definition[:fields].compact.size).to eq(2)
        expect(s_definition[:fields].fetch(:name)).to eq(:s)
        expect(s_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(s_definition)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value3)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value4)).to be_empty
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

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(2)
        expect(operator_method[:fields].compact.size).to eq(4)
        expect(operator_method[:fields].fetch(:name)).to eq(:[])
        expect(operator_method[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(2)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(2)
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

        expect(i_definition[:kind]).to eq(:variable_definition)
        expect(i_definition[:line]).to be_nil
        expect(i_definition[:fields].compact.size).to eq(2)
        expect(i_definition[:fields].fetch(:name)).to eq(:i)
        expect(i_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(operator_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(operator_method2[:kind]).to eq(:method_definition)
        expect(operator_method2[:line]).to eql(3)
        expect(operator_method2[:fields].compact.size).to eq(4)
        expect(operator_method2[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_method2[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(operator_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method2, :positional_parameters).size).to eq(2)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(3)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(i_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(3)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(operator_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method2, :body).size).to eq(1)

        expect(operator_method2_scope[:kind]).to eq(:scope)
        expect(operator_method2_scope[:line]).to eql(3)
        expect(operator_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method2_scope, :variables).size).to eq(4)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(i_definition2[:kind]).to eq(:variable_definition)
        expect(i_definition2[:line]).to be_nil
        expect(i_definition2[:fields].compact.size).to eq(2)
        expect(i_definition2[:fields].fetch(:name)).to eq(:i)
        expect(i_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition2)).to be_empty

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
        expect(operator_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(4)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(7)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(7)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(7)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(8)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(8)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(8)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(8)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(8)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(8)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(9)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(9)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_s, :value).size).to eq(1)

        expect(statements_node[:kind]).to eq(:statements)
        expect(statements_node[:line]).to eql(9)
        expect(statements_node[:fields].compact.size).to eq(1)
        expect(statements_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(statements_node).keys).to contain_exactly(:body)
        expect(children(statements_node, :body).size).to eq(3)

        expect(write_return_value[:kind]).to eq(:write)
        expect(write_return_value[:line]).to eql(9)
        expect(write_return_value[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value).keys).to contain_exactly(:target, :value)
        expect(write_return_value[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(9)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_return_value[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(9)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(write_return_value2[:kind]).to eq(:write)
        expect(write_return_value2[:line]).to eql(9)
        expect(write_return_value2[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value2).keys).to contain_exactly(:target, :value)
        expect(write_return_value2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value2, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(9)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_return_value2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(9)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(or_node[:kind]).to eq(:or)
        expect(or_node[:line]).to eql(9)
        expect(or_node[:fields].compact.size).to eq(1)
        expect(or_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(or_node).keys).to contain_exactly(:right, :left)
        expect(or_node[:blocks][:right][:reachable]).to be(false)
        expect(children(or_node, :right).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(9)
        expect(operator_call[:fields].compact.size).to eq(7)
        expect(operator_call[:fields].fetch(:nil_failure_class)).to eq(:NoMethodError)
        expect(operator_call[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(true)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method2.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(9)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(9)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(i_definition2.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(9)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node6)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(9)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(9)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(4)
        expect(populated_blocks(integer_node3)).to be_empty
        expect(children(or_node, :left).size).to eq(1)

        expect(operator_call2[:kind]).to eq(:call)
        expect(operator_call2[:line]).to eql(9)
        expect(operator_call2[:fields].compact.size).to eq(7)
        expect(operator_call2[:fields].fetch(:nil_failure_class)).to eq(:NoMethodError)
        expect(operator_call2[:fields].fetch(:name)).to eq(:[])
        expect(operator_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call2[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(9)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(operator_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call2, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(9)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(9)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node8)).to be_empty
      end
    end

    context "with logical assignments to an attribute and to an index whose values are used" do
      let(:source) { <<~RUBY }
        class Integer
          def x = nil
          def x=(v)
            v
          end
          def [](i) = 1
          def []=(i, v)
            v
          end
        end
        r = (2.x ||= 1.5)
        s = (2.x &&= 1.5)
        t = (2[0] ||= 2_147_483_648)
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:x_method) { children(integer_class_scope, :body).fetch(0) }
      let(:x_method_scope) { children(x_method, :body).fetch(0) }
      let(:return_value) { children(x_method_scope, :variables).fetch(1) }
      let(:x_method2) { children(integer_class_scope, :body).fetch(1) }
      let(:x_method2_scope) { children(x_method2, :body).fetch(0) }
      let(:return_value2) { children(x_method2_scope, :variables).fetch(2) }
      let(:v_definition) { children(x_method2_scope, :variables).fetch(1) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(2) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value3) { children(operator_method_scope, :variables).fetch(2) }
      let(:i_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:operator_method2) { children(integer_class_scope, :body).fetch(3) }
      let(:operator_method2_scope) { children(operator_method2, :body).fetch(0) }
      let(:return_value4) { children(operator_method2_scope, :variables).fetch(3) }
      let(:i_definition2) { children(operator_method2_scope, :variables).fetch(1) }
      let(:v_definition2) { children(operator_method2_scope, :variables).fetch(2) }
      let(:r_definition) { variable_definitions.fetch(1) }
      let(:return_value5) { variable_definitions.fetch(4) }
      let(:s_definition) { variable_definitions.fetch(2) }
      let(:return_value6) { variable_definitions.fetch(5) }
      let(:t_definition) { variable_definitions.fetch(3) }
      let(:return_value7) { variable_definitions.fetch(6) }
      let(:return_value8) { variable_definitions.fetch(7) }
      let(:write_r) { statements.fetch(1) }
      let(:statements_node) { children(write_r, :value).fetch(0) }
      let(:write_return_value) { children(statements_node, :body).fetch(0) }
      let(:or_node) { children(statements_node, :body).fetch(1) }
      let(:x_call) { children(or_node, :right).fetch(0) }
      let(:write_s) { statements.fetch(2) }
      let(:statements_node2) { children(write_s, :value).fetch(0) }
      let(:write_return_value2) { children(statements_node2, :body).fetch(0) }
      let(:and_node) { children(statements_node2, :body).fetch(1) }
      let(:x_call2) { children(and_node, :right).fetch(0) }
      let(:write_t) { statements.fetch(3) }
      let(:statements_node3) { children(write_t, :value).fetch(0) }
      let(:write_return_value3) { children(statements_node3, :body).fetch(0) }
      let(:write_return_value4) { children(statements_node3, :body).fetch(1) }
      let(:or_node2) { children(statements_node3, :body).fetch(2) }
      let(:operator_call) { children(or_node2, :right).fetch(0) }
      let(:operator_call2) { children(or_node2, :left).fetch(0) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(x_method_scope, :variables).fetch(0) }
      let(:nil_node) { children(x_method_scope, :body).fetch(0) }
      let(:parameter_node) { children(x_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(x_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(x_method2_scope, :body).fetch(0) }
      let(:parameter_node2) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(operator_method_scope, :variables).fetch(0) }
      let(:integer_node) { children(operator_method_scope, :body).fetch(0) }
      let(:parameter_node3) { children(operator_method2, :positional_parameters).fetch(0) }
      let(:parameter_node4) { children(operator_method2, :positional_parameters).fetch(1) }
      let(:variable_definition_node5) { children(operator_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(operator_method2_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_r, :target).fetch(0) }
      let(:local_variable_target_node2) { children(write_return_value, :target).fetch(0) }
      let(:integer_node2) { children(write_return_value, :value).fetch(0) }
      let(:call_node) { children(or_node, :left).fetch(0) }
      let(:local_variable_read_node3) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_read_node4) { children(x_call, :receiver).fetch(0) }
      let(:argument_node) { children(x_call, :arguments).fetch(0) }
      let(:float_node) { children(argument_node, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_s, :target).fetch(0) }
      let(:local_variable_target_node4) { children(write_return_value2, :target).fetch(0) }
      let(:integer_node3) { children(write_return_value2, :value).fetch(0) }
      let(:call_node2) { children(and_node, :left).fetch(0) }
      let(:local_variable_read_node5) { children(call_node2, :receiver).fetch(0) }
      let(:local_variable_read_node6) { children(x_call2, :receiver).fetch(0) }
      let(:argument_node2) { children(x_call2, :arguments).fetch(0) }
      let(:float_node2) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_target_node5) { children(write_t, :target).fetch(0) }
      let(:local_variable_target_node6) { children(write_return_value3, :target).fetch(0) }
      let(:integer_node4) { children(write_return_value3, :value).fetch(0) }
      let(:local_variable_target_node7) { children(write_return_value4, :target).fetch(0) }
      let(:integer_node5) { children(write_return_value4, :value).fetch(0) }
      let(:local_variable_read_node7) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node3) { children(operator_call, :arguments).fetch(0) }
      let(:local_variable_read_node8) { children(argument_node3, :value).fetch(0) }
      let(:argument_node4) { children(operator_call, :arguments).fetch(1) }
      let(:integer_node6) { children(argument_node4, :value).fetch(0) }
      let(:local_variable_read_node9) { children(operator_call2, :receiver).fetch(0) }
      let(:argument_node5) { children(operator_call2, :arguments).fetch(0) }
      let(:local_variable_read_node10) { children(argument_node5, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(8)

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

        expect(s_definition[:kind]).to eq(:variable_definition)
        expect(s_definition[:line]).to be_nil
        expect(s_definition[:fields].compact.size).to eq(2)
        expect(s_definition[:fields].fetch(:name)).to eq(:s)
        expect(s_definition[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(s_definition)).to be_empty

        expect(t_definition[:kind]).to eq(:variable_definition)
        expect(t_definition[:line]).to be_nil
        expect(t_definition[:fields].compact.size).to eq(2)
        expect(t_definition[:fields].fetch(:name)).to eq(:t)
        expect(t_definition[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(t_definition)).to be_empty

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

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value7)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value8)).to be_empty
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
        expect(children(integer_class_scope, :body).size).to eq(4)

        expect(x_method[:kind]).to eq(:method_definition)
        expect(x_method[:line]).to eql(2)
        expect(x_method[:fields].compact.size).to eq(4)
        expect(x_method[:fields].fetch(:name)).to eq(:x)
        expect(x_method[:fields].fetch(:kind)).to eq(:def)
        expect(x_method[:fields].fetch(:forwarding)).to be(false)
        expect(x_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(x_method).keys).to contain_exactly(:body)
        expect(x_method[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method, :body).size).to eq(1)

        expect(x_method_scope[:kind]).to eq(:scope)
        expect(x_method_scope[:line]).to eql(2)
        expect(x_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(x_method_scope).keys).to contain_exactly(:variables, :body)
        expect(x_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(x_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value)).to be_empty
        expect(x_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method_scope, :body).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(2)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(x_method2[:kind]).to eq(:method_definition)
        expect(x_method2[:line]).to eql(3)
        expect(x_method2[:fields].compact.size).to eq(4)
        expect(x_method2[:fields].fetch(:name)).to eq(:x=)
        expect(x_method2[:fields].fetch(:kind)).to eq(:def)
        expect(x_method2[:fields].fetch(:forwarding)).to be(false)
        expect(x_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(x_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(x_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(x_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(3)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(x_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method2, :body).size).to eq(1)

        expect(x_method2_scope[:kind]).to eq(:scope)
        expect(x_method2_scope[:line]).to eql(3)
        expect(x_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(x_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(x_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(x_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(v_definition)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value2)).to be_empty
        expect(x_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(4)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(6)
        expect(operator_method[:fields].compact.size).to eq(4)
        expect(operator_method[:fields].fetch(:name)).to eq(:[])
        expect(operator_method[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(6)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(6)
        expect(operator_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(i_definition[:kind]).to eq(:variable_definition)
        expect(i_definition[:line]).to be_nil
        expect(i_definition[:fields].compact.size).to eq(2)
        expect(i_definition[:fields].fetch(:name)).to eq(:i)
        expect(i_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty
        expect(operator_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(operator_method2[:kind]).to eq(:method_definition)
        expect(operator_method2[:line]).to eql(7)
        expect(operator_method2[:fields].compact.size).to eq(4)
        expect(operator_method2[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_method2[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(operator_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method2, :positional_parameters).size).to eq(2)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(7)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(i_definition2.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(7)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(v_definition2.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(operator_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method2, :body).size).to eq(1)

        expect(operator_method2_scope[:kind]).to eq(:scope)
        expect(operator_method2_scope[:line]).to eql(7)
        expect(operator_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method2_scope, :variables).size).to eq(4)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(i_definition2[:kind]).to eq(:variable_definition)
        expect(i_definition2[:line]).to be_nil
        expect(i_definition2[:fields].compact.size).to eq(2)
        expect(i_definition2[:fields].fetch(:name)).to eq(:i)
        expect(i_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(i_definition2)).to be_empty

        expect(v_definition2[:kind]).to eq(:variable_definition)
        expect(v_definition2[:line]).to be_nil
        expect(v_definition2[:fields].compact.size).to eq(2)
        expect(v_definition2[:fields].fetch(:name)).to eq(:v)
        expect(v_definition2[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(v_definition2)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(return_value4)).to be_empty
        expect(operator_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(8)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(v_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(11)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(11)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_r, :value).size).to eq(1)

        expect(statements_node[:kind]).to eq(:statements)
        expect(statements_node[:line]).to eql(11)
        expect(statements_node[:fields].compact.size).to eq(1)
        expect(statements_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(statements_node).keys).to contain_exactly(:body)
        expect(children(statements_node, :body).size).to eq(2)

        expect(write_return_value[:kind]).to eq(:write)
        expect(write_return_value[:line]).to eql(11)
        expect(write_return_value[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value).keys).to contain_exactly(:target, :value)
        expect(write_return_value[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(11)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_return_value[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(11)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(or_node[:kind]).to eq(:or)
        expect(or_node[:line]).to eql(11)
        expect(or_node[:fields].compact.size).to eq(1)
        expect(or_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(or_node).keys).to contain_exactly(:left, :right)
        expect(or_node[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node, :left).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(11)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:x)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(x_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(11)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(or_node[:blocks][:right][:reachable]).to be(true)
        expect(children(or_node, :right).size).to eq(1)

        expect(x_call[:kind]).to eq(:call)
        expect(x_call[:line]).to eql(11)
        expect(x_call[:fields].compact.size).to eq(6)
        expect(x_call[:fields].fetch(:name)).to eq(:x=)
        expect(x_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(x_call[:fields].fetch(:forwarding)).to be(false)
        expect(x_call[:fields].fetch(:attribute_write)).to be(true)
        expect(x_call[:fields].fetch(:callee)).to eql(x_method2.fetch(:id))
        expect(x_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(x_call).keys).to contain_exactly(:receiver, :arguments)
        expect(x_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(x_call, :receiver).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(11)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(x_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(x_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(11)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(11)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(12)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(12)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_s, :value).size).to eq(1)

        expect(statements_node2[:kind]).to eq(:statements)
        expect(statements_node2[:line]).to eql(12)
        expect(statements_node2[:fields].compact.size).to eq(1)
        expect(statements_node2[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(statements_node2).keys).to contain_exactly(:body)
        expect(children(statements_node2, :body).size).to eq(2)

        expect(write_return_value2[:kind]).to eq(:write)
        expect(write_return_value2[:line]).to eql(12)
        expect(write_return_value2[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value2).keys).to contain_exactly(:target, :value)
        expect(write_return_value2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value2, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(12)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_return_value2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value2, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(12)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(and_node[:kind]).to eq(:and)
        expect(and_node[:line]).to eql(12)
        expect(and_node[:fields].compact.size).to eq(1)
        expect(and_node[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(and_node).keys).to contain_exactly(:left, :right)
        expect(and_node[:blocks][:left][:reachable]).to be_nil
        expect(children(and_node, :left).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(12)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:x)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(x_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(12)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(and_node[:blocks][:right][:reachable]).to be(false)
        expect(children(and_node, :right).size).to eq(1)

        expect(x_call2[:kind]).to eq(:call)
        expect(x_call2[:line]).to eql(12)
        expect(x_call2[:fields].compact.size).to eq(6)
        expect(x_call2[:fields].fetch(:name)).to eq(:x=)
        expect(x_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(x_call2[:fields].fetch(:forwarding)).to be(false)
        expect(x_call2[:fields].fetch(:attribute_write)).to be(true)
        expect(x_call2[:fields].fetch(:callee)).to eql(x_method2.fetch(:id))
        expect(x_call2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(x_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(x_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(x_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(12)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(x_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(x_call2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(12)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(float_node2[:kind]).to eq(:float)
        expect(float_node2[:line]).to eql(12)
        expect(float_node2[:fields].compact.size).to eq(1)
        expect(float_node2[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node2)).to be_empty

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(13)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(13)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(children(write_t, :value).size).to eq(1)

        expect(statements_node3[:kind]).to eq(:statements)
        expect(statements_node3[:line]).to eql(13)
        expect(statements_node3[:fields].compact.size).to eq(1)
        expect(statements_node3[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(statements_node3).keys).to contain_exactly(:body)
        expect(children(statements_node3, :body).size).to eq(3)

        expect(write_return_value3[:kind]).to eq(:write)
        expect(write_return_value3[:line]).to eql(13)
        expect(write_return_value3[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value3).keys).to contain_exactly(:target, :value)
        expect(write_return_value3[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value3, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(13)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(write_return_value3[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value3, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(13)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(write_return_value4[:kind]).to eq(:write)
        expect(write_return_value4[:line]).to eql(13)
        expect(write_return_value4[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value4).keys).to contain_exactly(:target, :value)
        expect(write_return_value4[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value4, :target).size).to eq(1)

        expect(local_variable_target_node7[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node7[:line]).to eql(13)
        expect(local_variable_target_node7[:fields].compact.size).to eq(1)
        expect(local_variable_target_node7[:fields].fetch(:variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(local_variable_target_node7)).to be_empty
        expect(write_return_value4[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value4, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(13)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(or_node2[:kind]).to eq(:or)
        expect(or_node2[:line]).to eql(13)
        expect(or_node2[:fields].compact.size).to eq(1)
        expect(or_node2[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(or_node2).keys).to contain_exactly(:right, :left)
        expect(or_node2[:blocks][:right][:reachable]).to be(false)
        expect(children(or_node2, :right).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(13)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(true)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method2.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(13)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(2)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(13)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(i_definition2.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(13)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(return_value8.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node8)).to be_empty

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(13)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(v_definition2.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(13)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(2_147_483_648)
        expect(populated_blocks(integer_node6)).to be_empty
        expect(children(or_node2, :left).size).to eq(1)

        expect(operator_call2[:kind]).to eq(:call)
        expect(operator_call2[:line]).to eql(13)
        expect(operator_call2[:fields].compact.size).to eq(6)
        expect(operator_call2[:fields].fetch(:name)).to eq(:[])
        expect(operator_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call2[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(13)
        expect(local_variable_read_node9[:fields].compact.size).to eq(2)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
        expect(local_variable_read_node9[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node9)).to be_empty
        expect(operator_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call2, :arguments).size).to eq(1)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(13)
        expect(argument_node5[:fields].compact.size).to eq(1)
        expect(argument_node5[:fields].fetch(:parameter)).to eql(i_definition.fetch(:id))
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(local_variable_read_node10[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node10[:line]).to eql(13)
        expect(local_variable_read_node10[:fields].compact.size).to eq(2)
        expect(local_variable_read_node10[:fields].fetch(:variable)).to eql(return_value8.fetch(:id))
        expect(local_variable_read_node10[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node10)).to be_empty
      end
    end

    context "with safe navigation assignments to an attribute of a receiver that may be nil and of nil" do
      let(:source) { <<~RUBY }
        class Integer
          def x = 1
          def x=(v)
            v
          end
          def +(o) = o
        end
        t = true
        a = (t ? 1 : nil)
        r = (a&.x = 2)
        w = (a&.x += 1)
        s = (a&.x ||= 3)
        u = (nil&.x = (y = 4))
        z = y
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:x_method) { children(integer_class_scope, :body).fetch(0) }
      let(:x_method_scope) { children(x_method, :body).fetch(0) }
      let(:return_value) { children(x_method_scope, :variables).fetch(1) }
      let(:x_method2) { children(integer_class_scope, :body).fetch(1) }
      let(:x_method2_scope) { children(x_method2, :body).fetch(0) }
      let(:return_value2) { children(x_method2_scope, :variables).fetch(2) }
      let(:v_definition) { children(x_method2_scope, :variables).fetch(1) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(2) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value3) { children(operator_method_scope, :variables).fetch(2) }
      let(:o_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:t_definition) { variable_definitions.fetch(1) }
      let(:a_definition) { variable_definitions.fetch(2) }
      let(:r_definition) { variable_definitions.fetch(3) }
      let(:w_definition) { variable_definitions.fetch(4) }
      let(:return_value4) { variable_definitions.fetch(9) }
      let(:s_definition) { variable_definitions.fetch(5) }
      let(:return_value5) { variable_definitions.fetch(10) }
      let(:u_definition) { variable_definitions.fetch(6) }
      let(:y_definition) { variable_definitions.fetch(7) }
      let(:z_definition) { variable_definitions.fetch(8) }
      let(:write_t) { statements.fetch(1) }
      let(:write_a) { statements.fetch(2) }
      let(:write_r) { statements.fetch(3) }
      let(:x_call) { children(write_r, :value).fetch(0) }
      let(:write_w) { statements.fetch(4) }
      let(:statements_node) { children(write_w, :value).fetch(0) }
      let(:write_return_value) { children(statements_node, :body).fetch(0) }
      let(:x_call2) { children(statements_node, :body).fetch(1) }
      let(:argument_node) { children(x_call2, :arguments).fetch(0) }
      let(:operator_call) { children(argument_node, :value).fetch(0) }
      let(:write_s) { statements.fetch(5) }
      let(:statements_node2) { children(write_s, :value).fetch(0) }
      let(:write_return_value2) { children(statements_node2, :body).fetch(0) }
      let(:or_node) { children(statements_node2, :body).fetch(1) }
      let(:x_call3) { children(or_node, :right).fetch(0) }
      let(:write_u) { statements.fetch(6) }
      let(:write_z) { statements.fetch(7) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(x_method_scope, :variables).fetch(0) }
      let(:integer_node) { children(x_method_scope, :body).fetch(0) }
      let(:parameter_node) { children(x_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(x_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(x_method2_scope, :body).fetch(0) }
      let(:parameter_node2) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(operator_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(operator_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_a, :target).fetch(0) }
      let(:if_node) { children(write_a, :value).fetch(0) }
      let(:local_variable_read_node3) { children(if_node, :predicate).fetch(0) }
      let(:integer_node2) { children(if_node, :statements).fetch(0) }
      let(:nil_node) { children(if_node, :subsequent).fetch(0) }
      let(:local_variable_target_node3) { children(write_r, :target).fetch(0) }
      let(:local_variable_read_node4) { children(x_call, :receiver).fetch(0) }
      let(:argument_node2) { children(x_call, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_w, :target).fetch(0) }
      let(:local_variable_target_node5) { children(write_return_value, :target).fetch(0) }
      let(:local_variable_read_node5) { children(write_return_value, :value).fetch(0) }
      let(:local_variable_read_node6) { children(x_call2, :receiver).fetch(0) }
      let(:argument_node3) { children(operator_call, :arguments).fetch(0) }
      let(:integer_node4) { children(argument_node3, :value).fetch(0) }
      let(:call_node) { children(operator_call, :receiver).fetch(0) }
      let(:local_variable_read_node7) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_target_node6) { children(write_s, :target).fetch(0) }
      let(:local_variable_target_node7) { children(write_return_value2, :target).fetch(0) }
      let(:local_variable_read_node8) { children(write_return_value2, :value).fetch(0) }
      let(:call_node2) { children(or_node, :left).fetch(0) }
      let(:local_variable_read_node9) { children(call_node2, :receiver).fetch(0) }
      let(:local_variable_read_node10) { children(x_call3, :receiver).fetch(0) }
      let(:argument_node4) { children(x_call3, :arguments).fetch(0) }
      let(:integer_node5) { children(argument_node4, :value).fetch(0) }
      let(:local_variable_target_node8) { children(write_u, :target).fetch(0) }
      let(:call_node3) { children(write_u, :value).fetch(0) }
      let(:nil_node2) { children(call_node3, :receiver).fetch(0) }
      let(:argument_node5) { children(call_node3, :arguments).fetch(0) }
      let(:write_node) { children(argument_node5, :value).fetch(0) }
      let(:local_variable_target_node9) { children(write_node, :target).fetch(0) }
      let(:integer_node6) { children(write_node, :value).fetch(0) }
      let(:local_variable_target_node10) { children(write_z, :target).fetch(0) }
      let(:local_variable_read_node11) { children(write_z, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(11)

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

        expect(w_definition[:kind]).to eq(:variable_definition)
        expect(w_definition[:line]).to be_nil
        expect(w_definition[:fields].compact.size).to eq(2)
        expect(w_definition[:fields].fetch(:name)).to eq(:w)
        expect(w_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(w_definition)).to be_empty

        expect(s_definition[:kind]).to eq(:variable_definition)
        expect(s_definition[:line]).to be_nil
        expect(s_definition[:fields].compact.size).to eq(2)
        expect(s_definition[:fields].fetch(:name)).to eq(:s)
        expect(s_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(s_definition)).to be_empty

        expect(u_definition[:kind]).to eq(:variable_definition)
        expect(u_definition[:line]).to be_nil
        expect(u_definition[:fields].compact.size).to eq(2)
        expect(u_definition[:fields].fetch(:name)).to eq(:u)
        expect(u_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(u_definition)).to be_empty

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
        expect(z_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(z_definition)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value4)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value5)).to be_empty
        expect(statements.size).to eq(8)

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

        expect(x_method[:kind]).to eq(:method_definition)
        expect(x_method[:line]).to eql(2)
        expect(x_method[:fields].compact.size).to eq(4)
        expect(x_method[:fields].fetch(:name)).to eq(:x)
        expect(x_method[:fields].fetch(:kind)).to eq(:def)
        expect(x_method[:fields].fetch(:forwarding)).to be(false)
        expect(x_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(x_method).keys).to contain_exactly(:body)
        expect(x_method[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method, :body).size).to eq(1)

        expect(x_method_scope[:kind]).to eq(:scope)
        expect(x_method_scope[:line]).to eql(2)
        expect(x_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(x_method_scope).keys).to contain_exactly(:variables, :body)
        expect(x_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(x_method_scope, :variables).size).to eq(2)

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
        expect(x_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(x_method2[:kind]).to eq(:method_definition)
        expect(x_method2[:line]).to eql(3)
        expect(x_method2[:fields].compact.size).to eq(4)
        expect(x_method2[:fields].fetch(:name)).to eq(:x=)
        expect(x_method2[:fields].fetch(:kind)).to eq(:def)
        expect(x_method2[:fields].fetch(:forwarding)).to be(false)
        expect(x_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(x_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(x_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(x_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(3)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(x_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method2, :body).size).to eq(1)

        expect(x_method2_scope[:kind]).to eq(:scope)
        expect(x_method2_scope[:line]).to eql(3)
        expect(x_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(x_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(x_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(x_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node3)).to be_empty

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
        expect(x_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(x_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(4)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(6)
        expect(operator_method[:fields].compact.size).to eq(4)
        expect(operator_method[:fields].fetch(:name)).to eq(:+)
        expect(operator_method[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(6)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(o_definition.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(6)
        expect(operator_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node4)).to be_empty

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

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(6)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(o_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(8)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(8)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(8)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(9)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(9)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(9)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(9)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(9)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(9)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(10)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(10)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_r, :value).size).to eq(1)

        expect(x_call[:kind]).to eq(:call)
        expect(x_call[:line]).to eql(10)
        expect(x_call[:fields].compact.size).to eq(6)
        expect(x_call[:fields].fetch(:name)).to eq(:x=)
        expect(x_call[:fields].fetch(:safe_navigation)).to be(true)
        expect(x_call[:fields].fetch(:forwarding)).to be(false)
        expect(x_call[:fields].fetch(:attribute_write)).to be(true)
        expect(x_call[:fields].fetch(:callee)).to eql(x_method2.fetch(:id))
        expect(x_call[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(x_call).keys).to contain_exactly(:receiver, :arguments)
        expect(x_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(x_call, :receiver).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(10)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(x_call[:blocks][:arguments][:reachable]).to be(true)
        expect(children(x_call, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(10)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(10)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(write_w[:kind]).to eq(:write)
        expect(write_w[:line]).to eql(11)
        expect(write_w[:fields].compact).to be_empty
        expect(populated_blocks(write_w).keys).to contain_exactly(:target, :value)
        expect(write_w[:blocks][:target][:reachable]).to be_nil
        expect(children(write_w, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(11)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(w_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_w, :value).size).to eq(1)

        expect(statements_node[:kind]).to eq(:statements)
        expect(statements_node[:line]).to eql(11)
        expect(statements_node[:fields].compact.size).to eq(1)
        expect(statements_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(statements_node).keys).to contain_exactly(:body)
        expect(children(statements_node, :body).size).to eq(2)

        expect(write_return_value[:kind]).to eq(:write)
        expect(write_return_value[:line]).to eql(11)
        expect(write_return_value[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value).keys).to contain_exactly(:target, :value)
        expect(write_return_value[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(11)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_return_value[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value, :value).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(11)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node5)).to be_empty

        expect(x_call2[:kind]).to eq(:call)
        expect(x_call2[:line]).to eql(11)
        expect(x_call2[:fields].compact.size).to eq(6)
        expect(x_call2[:fields].fetch(:name)).to eq(:x=)
        expect(x_call2[:fields].fetch(:safe_navigation)).to be(true)
        expect(x_call2[:fields].fetch(:forwarding)).to be(false)
        expect(x_call2[:fields].fetch(:attribute_write)).to be(true)
        expect(x_call2[:fields].fetch(:callee)).to eql(x_method2.fetch(:id))
        expect(x_call2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(x_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(x_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(x_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(11)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(x_call2[:blocks][:arguments][:reachable]).to be(true)
        expect(children(x_call2, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(11)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(children(argument_node, :value).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(11)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:+)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:arguments, :receiver)
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(11)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(o_definition.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(11)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node4)).to be_empty
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(11)
        expect(call_node[:fields].compact.size).to eq(7)
        expect(call_node[:fields].fetch(:nil_failure_class)).to eq(:NoMethodError)
        expect(call_node[:fields].fetch(:name)).to eq(:x)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(x_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(11)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node7)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(12)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(12)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(children(write_s, :value).size).to eq(1)

        expect(statements_node2[:kind]).to eq(:statements)
        expect(statements_node2[:line]).to eql(12)
        expect(statements_node2[:fields].compact.size).to eq(1)
        expect(statements_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(statements_node2).keys).to contain_exactly(:body)
        expect(children(statements_node2, :body).size).to eq(2)

        expect(write_return_value2[:kind]).to eq(:write)
        expect(write_return_value2[:line]).to eql(12)
        expect(write_return_value2[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value2).keys).to contain_exactly(:target, :value)
        expect(write_return_value2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value2, :target).size).to eq(1)

        expect(local_variable_target_node7[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node7[:line]).to eql(12)
        expect(local_variable_target_node7[:fields].compact.size).to eq(1)
        expect(local_variable_target_node7[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(local_variable_target_node7)).to be_empty
        expect(write_return_value2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value2, :value).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(12)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node8)).to be_empty

        expect(or_node[:kind]).to eq(:or)
        expect(or_node[:line]).to eql(12)
        expect(or_node[:fields].compact.size).to eq(1)
        expect(or_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(or_node).keys).to contain_exactly(:left, :right)
        expect(or_node[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node, :left).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(12)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:x)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(true)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(x_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(12)
        expect(local_variable_read_node9[:fields].compact.size).to eq(2)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(local_variable_read_node9[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node9)).to be_empty
        expect(call_node2[:blocks][:arguments][:reachable]).to be(true)
        expect(children(call_node2, :arguments).size).to eq(0)
        expect(or_node[:blocks][:right][:reachable]).to be(true)
        expect(children(or_node, :right).size).to eq(1)

        expect(x_call3[:kind]).to eq(:call)
        expect(x_call3[:line]).to eql(12)
        expect(x_call3[:fields].compact.size).to eq(6)
        expect(x_call3[:fields].fetch(:name)).to eq(:x=)
        expect(x_call3[:fields].fetch(:safe_navigation)).to be(true)
        expect(x_call3[:fields].fetch(:forwarding)).to be(false)
        expect(x_call3[:fields].fetch(:attribute_write)).to be(true)
        expect(x_call3[:fields].fetch(:callee)).to eql(x_method2.fetch(:id))
        expect(x_call3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(x_call3).keys).to contain_exactly(:receiver, :arguments)
        expect(x_call3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(x_call3, :receiver).size).to eq(1)

        expect(local_variable_read_node10[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node10[:line]).to eql(12)
        expect(local_variable_read_node10[:fields].compact.size).to eq(2)
        expect(local_variable_read_node10[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(local_variable_read_node10[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node10)).to be_empty
        expect(x_call3[:blocks][:arguments][:reachable]).to be(true)
        expect(children(x_call3, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(12)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(12)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(write_u[:kind]).to eq(:write)
        expect(write_u[:line]).to eql(13)
        expect(write_u[:fields].compact).to be_empty
        expect(populated_blocks(write_u).keys).to contain_exactly(:target, :value)
        expect(write_u[:blocks][:target][:reachable]).to be_nil
        expect(children(write_u, :target).size).to eq(1)

        expect(local_variable_target_node8[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node8[:line]).to eql(13)
        expect(local_variable_target_node8[:fields].compact.size).to eq(1)
        expect(local_variable_target_node8[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node8)).to be_empty
        expect(children(write_u, :value).size).to eq(1)

        expect(call_node3[:kind]).to eq(:call)
        expect(call_node3[:line]).to eql(13)
        expect(call_node3[:fields].compact.size).to eq(5)
        expect(call_node3[:fields].fetch(:name)).to eq(:x=)
        expect(call_node3[:fields].fetch(:safe_navigation)).to be(true)
        expect(call_node3[:fields].fetch(:forwarding)).to be(false)
        expect(call_node3[:fields].fetch(:attribute_write)).to be(true)
        expect(call_node3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_node3).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node3, :receiver).size).to eq(1)

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(13)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty
        expect(call_node3[:blocks][:arguments][:reachable]).to be(false)
        expect(children(call_node3, :arguments).size).to eq(1)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(13)
        expect(argument_node5[:fields].compact).to be_empty
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(13)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node9[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node9[:line]).to eql(13)
        expect(local_variable_target_node9[:fields].compact.size).to eq(1)
        expect(local_variable_target_node9[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node9)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(13)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(4)
        expect(populated_blocks(integer_node6)).to be_empty

        expect(write_z[:kind]).to eq(:write)
        expect(write_z[:line]).to eql(14)
        expect(write_z[:fields].compact).to be_empty
        expect(populated_blocks(write_z).keys).to contain_exactly(:target, :value)
        expect(write_z[:blocks][:target][:reachable]).to be_nil
        expect(children(write_z, :target).size).to eq(1)

        expect(local_variable_target_node10[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node10[:line]).to eql(14)
        expect(local_variable_target_node10[:fields].compact.size).to eq(1)
        expect(local_variable_target_node10[:fields].fetch(:variable)).to eql(z_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node10)).to be_empty
        expect(write_z[:blocks][:value][:reachable]).to be_nil
        expect(children(write_z, :value).size).to eq(1)

        expect(local_variable_read_node11[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node11[:line]).to eql(14)
        expect(local_variable_read_node11[:fields].compact.size).to eq(2)
        expect(local_variable_read_node11[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(local_variable_read_node11[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node11)).to be_empty
      end
    end
  end
end
