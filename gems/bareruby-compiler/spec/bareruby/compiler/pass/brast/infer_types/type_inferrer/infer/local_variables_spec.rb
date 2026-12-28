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

    context "with a local variable read into another local variable" do
      let(:source) { <<~RUBY }
        a = 1
        b = a
      RUBY

      let(:a_definition) { variable_definitions.fetch(1) }
      let(:b_definition) { variable_definitions.fetch(2) }
      let(:write_node) { statements.fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }
      let(:write_node2) { statements.fetch(1) }
      let(:local_variable_target_node2) { children(write_node2, :target).fetch(0) }
      let(:local_variable_read_node) { children(write_node2, :value).fetch(0) }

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
        expect(a_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(b_definition)).to be_empty
        expect(statements.size).to eq(2)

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

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(2)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty
      end
    end

    context "with an assignment in the body of an if" do
      let(:source) { <<~RUBY }
        if true
          b = 1
        end
      RUBY

      let(:b_definition) { variable_definitions.fetch(1) }
      let(:if_node) { statements.fetch(0) }
      let(:true_kind_node) { children(if_node, :predicate).fetch(0) }
      let(:write_node) { children(if_node, :statements).fetch(0) }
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

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(1)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(1)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(2)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(2)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(false)
        expect(children(if_node, :subsequent).size).to eq(0)
      end
    end

    context "with a local variable assigned a 32-bit and then a 64-bit integer" do
      let(:source) { <<~RUBY }
        a = 1
        a = 3_000_000_000
      RUBY

      let(:a_definition) { variable_definitions.fetch(1) }
      let(:write_node) { statements.fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }
      let(:write_node2) { statements.fetch(1) }
      let(:local_variable_target_node2) { children(write_node2, :target).fetch(0) }
      let(:integer_node2) { children(write_node2, :value).fetch(0) }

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
        expect(statements.size).to eq(2)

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

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(2)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(3_000_000_000)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with a local variable assigned an 8-bit and then a 16-bit unsigned integer" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :byte, function: :byte, returns: Byte, parameters: {}
          Primitive.native_def :half, function: :half, returns: UInt16, parameters: {}
        end
        a = 1.byte
        a = 1.half
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:byte_method) { children(integer_class_scope, :body).fetch(0) }
      let(:byte_method_scope) { children(byte_method, :body).fetch(0) }
      let(:return_value) { children(byte_method_scope, :variables).fetch(1) }
      let(:half_method) { children(integer_class_scope, :body).fetch(1) }
      let(:half_method_scope) { children(half_method, :body).fetch(0) }
      let(:return_value2) { children(half_method_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:write_a) { statements.fetch(1) }
      let(:write_a2) { statements.fetch(2) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(byte_method_scope, :variables).fetch(0) }
      let(:variable_definition_node3) { children(half_method_scope, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:call_node) { children(write_a, :value).fetch(0) }
      let(:integer_node) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_target_node2) { children(write_a2, :target).fetch(0) }
      let(:call_node2) { children(write_a2, :value).fetch(0) }
      let(:integer_node2) { children(call_node2, :receiver).fetch(0) }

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
        expect(a_definition[:fields].fetch(:type)).to eq(:UInt16)
        expect(populated_blocks(a_definition)).to be_empty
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
        expect(children(integer_class_scope, :body).size).to eq(2)

        expect(byte_method[:kind]).to eq(:method_definition)
        expect(byte_method[:line]).to eql(2)
        expect(byte_method[:fields].compact.size).to eq(5)
        expect(byte_method[:fields].fetch(:name)).to eq(:byte)
        expect(byte_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(byte_method[:fields].fetch(:function)).to eq(:byte)
        expect(byte_method[:fields].fetch(:forwarding)).to be(false)
        expect(byte_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(byte_method).keys).to contain_exactly(:body)
        expect(byte_method[:blocks][:body][:reachable]).to be_nil
        expect(children(byte_method, :body).size).to eq(1)

        expect(byte_method_scope[:kind]).to eq(:scope)
        expect(byte_method_scope[:line]).to eql(2)
        expect(byte_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(byte_method_scope).keys).to contain_exactly(:variables)
        expect(byte_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(byte_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(1)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:UInt8)
        expect(populated_blocks(return_value)).to be_empty

        expect(half_method[:kind]).to eq(:method_definition)
        expect(half_method[:line]).to eql(3)
        expect(half_method[:fields].compact.size).to eq(5)
        expect(half_method[:fields].fetch(:name)).to eq(:half)
        expect(half_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(half_method[:fields].fetch(:function)).to eq(:half)
        expect(half_method[:fields].fetch(:forwarding)).to be(false)
        expect(half_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(half_method).keys).to contain_exactly(:body)
        expect(half_method[:blocks][:body][:reachable]).to be_nil
        expect(children(half_method, :body).size).to eq(1)

        expect(half_method_scope[:kind]).to eq(:scope)
        expect(half_method_scope[:line]).to eql(3)
        expect(half_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(half_method_scope).keys).to contain_exactly(:variables)
        expect(half_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(half_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(1)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:UInt16)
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
        expect(call_node[:fields].fetch(:name)).to eq(:byte)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(byte_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:UInt8)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_a2[:kind]).to eq(:write)
        expect(write_a2[:line]).to eql(6)
        expect(write_a2[:fields].compact).to be_empty
        expect(populated_blocks(write_a2).keys).to contain_exactly(:target, :value)
        expect(write_a2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a2, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(6)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_a2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a2, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(6)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:half)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(half_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:UInt16)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(6)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with local variables read after an assignment in one branch, in both branches and in their own value" do
      let(:source) { <<~RUBY }
        t = true
        if t then x = 1 end
        y = x
        if t then z = 1 else z = 2 end
        w = z
        v = v
      RUBY

      let(:t_definition) { variable_definitions.fetch(1) }
      let(:x_definition) { variable_definitions.fetch(2) }
      let(:y_definition) { variable_definitions.fetch(3) }
      let(:z_definition) { variable_definitions.fetch(4) }
      let(:w_definition) { variable_definitions.fetch(5) }
      let(:v_definition) { variable_definitions.fetch(6) }
      let(:write_t) { statements.fetch(0) }
      let(:conditional) { statements.fetch(1) }
      let(:write_y) { statements.fetch(2) }
      let(:conditional2) { statements.fetch(3) }
      let(:write_w) { statements.fetch(4) }
      let(:write_v) { statements.fetch(5) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_read_node) { children(conditional, :predicate).fetch(0) }
      let(:write_node) { children(conditional, :statements).fetch(0) }
      let(:local_variable_target_node2) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_y, :target).fetch(0) }
      let(:local_variable_read_node2) { children(write_y, :value).fetch(0) }
      let(:local_variable_read_node3) { children(conditional2, :predicate).fetch(0) }
      let(:write_node2) { children(conditional2, :statements).fetch(0) }
      let(:local_variable_target_node4) { children(write_node2, :target).fetch(0) }
      let(:integer_node2) { children(write_node2, :value).fetch(0) }
      let(:write_node3) { children(conditional2, :subsequent).fetch(0) }
      let(:local_variable_target_node5) { children(write_node3, :target).fetch(0) }
      let(:integer_node3) { children(write_node3, :value).fetch(0) }
      let(:local_variable_target_node6) { children(write_w, :target).fetch(0) }
      let(:local_variable_read_node4) { children(write_w, :value).fetch(0) }
      let(:local_variable_target_node7) { children(write_v, :target).fetch(0) }
      let(:local_variable_read_node5) { children(write_v, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(7)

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
        expect(z_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(z_definition)).to be_empty

        expect(w_definition[:kind]).to eq(:variable_definition)
        expect(w_definition[:line]).to be_nil
        expect(w_definition[:fields].compact.size).to eq(2)
        expect(w_definition[:fields].fetch(:name)).to eq(:w)
        expect(w_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(w_definition)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(v_definition)).to be_empty
        expect(statements.size).to eq(6)

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(1)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(1)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(2)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(conditional).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(conditional[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(conditional[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional, :statements).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(2)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional, :subsequent).size).to eq(0)

        expect(write_y[:kind]).to eq(:write)
        expect(write_y[:line]).to eql(3)
        expect(write_y[:fields].compact).to be_empty
        expect(populated_blocks(write_y).keys).to contain_exactly(:target, :value)
        expect(write_y[:blocks][:target][:reachable]).to be_nil
        expect(children(write_y, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(3)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_y[:blocks][:value][:reachable]).to be_nil
        expect(children(write_y, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(3)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(conditional2[:kind]).to eq(:if)
        expect(conditional2[:line]).to eql(4)
        expect(conditional2[:fields].compact.size).to eq(1)
        expect(conditional2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(conditional2).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(conditional2[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional2, :predicate).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(4)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(conditional2[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional2, :statements).size).to eq(1)

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(4)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(4)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(z_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(4)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(conditional2[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional2, :subsequent).size).to eq(1)

        expect(write_node3[:kind]).to eq(:write)
        expect(write_node3[:line]).to eql(4)
        expect(write_node3[:fields].compact).to be_empty
        expect(populated_blocks(write_node3).keys).to contain_exactly(:target, :value)
        expect(write_node3[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node3, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(4)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(z_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(4)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(write_w[:kind]).to eq(:write)
        expect(write_w[:line]).to eql(5)
        expect(write_w[:fields].compact).to be_empty
        expect(populated_blocks(write_w).keys).to contain_exactly(:target, :value)
        expect(write_w[:blocks][:target][:reachable]).to be_nil
        expect(children(write_w, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(5)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(w_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(write_w[:blocks][:value][:reachable]).to be_nil
        expect(children(write_w, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(5)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(z_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(write_v[:kind]).to eq(:write)
        expect(write_v[:line]).to eql(6)
        expect(write_v[:fields].compact).to be_empty
        expect(populated_blocks(write_v).keys).to contain_exactly(:target, :value)
        expect(write_v[:blocks][:target][:reachable]).to be_nil
        expect(children(write_v, :target).size).to eq(1)

        expect(local_variable_target_node7[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node7[:line]).to eql(6)
        expect(local_variable_target_node7[:fields].compact.size).to eq(1)
        expect(local_variable_target_node7[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node7)).to be_empty
        expect(write_v[:blocks][:value][:reachable]).to be_nil
        expect(children(write_v, :value).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(6)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
      end
    end

    context "with logical assignments to an unassigned local variable and to a local variable that holds nil" do
      let(:source) { <<~RUBY }
        r = (a ||= 1)
        b = nil
        s = (b &&= 1.5)
      RUBY

      let(:r_definition) { variable_definitions.fetch(1) }
      let(:a_definition) { variable_definitions.fetch(2) }
      let(:b_definition) { variable_definitions.fetch(3) }
      let(:s_definition) { variable_definitions.fetch(4) }
      let(:write_r) { statements.fetch(0) }
      let(:write_b) { statements.fetch(1) }
      let(:write_s) { statements.fetch(2) }
      let(:local_variable_target_node) { children(write_r, :target).fetch(0) }
      let(:or_node) { children(write_r, :value).fetch(0) }
      let(:local_variable_read_node) { children(or_node, :left).fetch(0) }
      let(:write_node) { children(or_node, :right).fetch(0) }
      let(:local_variable_target_node2) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_b, :target).fetch(0) }
      let(:nil_node) { children(write_b, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_s, :target).fetch(0) }
      let(:and_node) { children(write_s, :value).fetch(0) }
      let(:local_variable_read_node2) { children(and_node, :left).fetch(0) }
      let(:write_node2) { children(and_node, :right).fetch(0) }
      let(:local_variable_target_node5) { children(write_node2, :target).fetch(0) }
      let(:float_node) { children(write_node2, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(5)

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

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(b_definition)).to be_empty

        expect(s_definition[:kind]).to eq(:variable_definition)
        expect(s_definition[:line]).to be_nil
        expect(s_definition[:fields].compact.size).to eq(2)
        expect(s_definition[:fields].fetch(:name)).to eq(:s)
        expect(s_definition[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(s_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(1)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_r[:blocks][:value][:reachable]).to be_nil
        expect(children(write_r, :value).size).to eq(1)

        expect(or_node[:kind]).to eq(:or)
        expect(or_node[:line]).to eql(1)
        expect(or_node[:fields].compact.size).to eq(1)
        expect(or_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(or_node).keys).to contain_exactly(:left, :right)
        expect(or_node[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node, :left).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(1)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(or_node[:blocks][:right][:reachable]).to be(true)
        expect(children(or_node, :right).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(1)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(1)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(2)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(2)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_b[:blocks][:value][:reachable]).to be_nil
        expect(children(write_b, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(2)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(3)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(3)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_s[:blocks][:value][:reachable]).to be_nil
        expect(children(write_s, :value).size).to eq(1)

        expect(and_node[:kind]).to eq(:and)
        expect(and_node[:line]).to eql(3)
        expect(and_node[:fields].compact.size).to eq(1)
        expect(and_node[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(and_node).keys).to contain_exactly(:left, :right)
        expect(and_node[:blocks][:left][:reachable]).to be_nil
        expect(children(and_node, :left).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(3)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(and_node[:blocks][:right][:reachable]).to be(false)
        expect(children(and_node, :right).size).to eq(1)

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(3)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(3)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(3)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty
      end
    end

    context "with local variables read after or-assignments to an unassigned variable and to one that may be nil" do
      let(:source) { <<~RUBY }
        t = true
        a ||= 1
        b = a
        c = (t ? 2 : nil)
        c ||= 3
        d = c
      RUBY

      let(:t_definition) { variable_definitions.fetch(1) }
      let(:a_definition) { variable_definitions.fetch(2) }
      let(:b_definition) { variable_definitions.fetch(3) }
      let(:c_definition) { variable_definitions.fetch(4) }
      let(:d_definition) { variable_definitions.fetch(5) }
      let(:write_t) { statements.fetch(0) }
      let(:or_node) { statements.fetch(1) }
      let(:write_b) { statements.fetch(2) }
      let(:write_c) { statements.fetch(3) }
      let(:or_node2) { statements.fetch(4) }
      let(:write_d) { statements.fetch(5) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_read_node) { children(or_node, :left).fetch(0) }
      let(:write_node) { children(or_node, :right).fetch(0) }
      let(:local_variable_target_node2) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_b, :target).fetch(0) }
      let(:local_variable_read_node2) { children(write_b, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_c, :target).fetch(0) }
      let(:if_node) { children(write_c, :value).fetch(0) }
      let(:local_variable_read_node3) { children(if_node, :predicate).fetch(0) }
      let(:integer_node2) { children(if_node, :statements).fetch(0) }
      let(:nil_node) { children(if_node, :subsequent).fetch(0) }
      let(:local_variable_read_node4) { children(or_node2, :left).fetch(0) }
      let(:write_node2) { children(or_node2, :right).fetch(0) }
      let(:local_variable_target_node5) { children(write_node2, :target).fetch(0) }
      let(:integer_node3) { children(write_node2, :value).fetch(0) }
      let(:local_variable_target_node6) { children(write_d, :target).fetch(0) }
      let(:local_variable_read_node5) { children(write_d, :value).fetch(0) }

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
        expect(c_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(c_definition)).to be_empty

        expect(d_definition[:kind]).to eq(:variable_definition)
        expect(d_definition[:line]).to be_nil
        expect(d_definition[:fields].compact.size).to eq(2)
        expect(d_definition[:fields].fetch(:name)).to eq(:d)
        expect(d_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(d_definition)).to be_empty
        expect(statements.size).to eq(6)

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(1)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(1)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(or_node[:kind]).to eq(:or)
        expect(or_node[:line]).to eql(2)
        expect(or_node[:fields].compact.size).to eq(1)
        expect(or_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(or_node).keys).to contain_exactly(:left, :right)
        expect(or_node[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node, :left).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(or_node[:blocks][:right][:reachable]).to be(true)
        expect(children(or_node, :right).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(2)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(3)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(3)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_b[:blocks][:value][:reachable]).to be_nil
        expect(children(write_b, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(3)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(4)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(4)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(4)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(4)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(4)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(4)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(or_node2[:kind]).to eq(:or)
        expect(or_node2[:line]).to eql(5)
        expect(or_node2[:fields].compact.size).to eq(1)
        expect(or_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(or_node2).keys).to contain_exactly(:left, :right)
        expect(or_node2[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node2, :left).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(5)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(or_node2[:blocks][:right][:reachable]).to be(true)
        expect(children(or_node2, :right).size).to eq(1)

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(5)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(5)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(5)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(write_d[:kind]).to eq(:write)
        expect(write_d[:line]).to eql(6)
        expect(write_d[:fields].compact).to be_empty
        expect(populated_blocks(write_d).keys).to contain_exactly(:target, :value)
        expect(write_d[:blocks][:target][:reachable]).to be_nil
        expect(children(write_d, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(6)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(write_d[:blocks][:value][:reachable]).to be_nil
        expect(children(write_d, :value).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(6)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
      end
    end

    context "with a parameter read after its default assigns nil to it and then gives an integer" do
      let(:source) { <<~RUBY }
        #{prelude}def m(v = (v = nil; 1))
          w = v
        end
        m
      RUBY

      let(:m_method) { statements.fetch(2) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(3) }
      let(:v_definition) { children(m_method_scope, :variables).fetch(1) }
      let(:w_definition) { children(m_method_scope, :variables).fetch(2) }
      let(:m_call) { statements.fetch(3) }
      let(:parameter_node) { children(m_method, :positional_parameters).fetch(0) }
      let(:write_node) { children(parameter_node, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:nil_node) { children(write_node, :value).fetch(0) }
      let(:integer_node) { children(parameter_node, :value).fetch(1) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:write_node2) { children(m_method_scope, :body).fetch(0) }
      let(:local_variable_target_node2) { children(write_node2, :target).fetch(0) }
      let(:local_variable_read_node) { children(write_node2, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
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

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(5)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(5)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(5)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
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

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(v_definition)).to be_empty

        expect(w_definition[:kind]).to eq(:variable_definition)
        expect(w_definition[:line]).to be_nil
        expect(w_definition[:fields].compact.size).to eq(2)
        expect(w_definition[:fields].fetch(:name)).to eq(:w)
        expect(w_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(w_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(6)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(6)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(w_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(m_call[:kind]).to eq(:call)
        expect(m_call[:line]).to eql(8)
        expect(m_call[:fields].compact.size).to eq(6)
        expect(m_call[:fields].fetch(:name)).to eq(:m)
        expect(m_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(m_call[:fields].fetch(:forwarding)).to be(false)
        expect(m_call[:fields].fetch(:attribute_write)).to be(false)
        expect(m_call[:fields].fetch(:callee)).to eql(m_method.fetch(:id))
        expect(m_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(m_call)).to be_empty
      end
    end

    context "with local variables read after an assignment of an integer, of nil and in a modifier if" do
      let(:source) { <<~RUBY }
        t = true
        x = 1
        y = x
        x = nil
        z = x
        u = 1 if t
        v = u
      RUBY

      let(:t_definition) { variable_definitions.fetch(1) }
      let(:x_definition) { variable_definitions.fetch(2) }
      let(:y_definition) { variable_definitions.fetch(3) }
      let(:z_definition) { variable_definitions.fetch(4) }
      let(:u_definition) { variable_definitions.fetch(5) }
      let(:v_definition) { variable_definitions.fetch(6) }
      let(:write_t) { statements.fetch(0) }
      let(:write_x) { statements.fetch(1) }
      let(:write_y) { statements.fetch(2) }
      let(:write_x2) { statements.fetch(3) }
      let(:write_z) { statements.fetch(4) }
      let(:conditional) { statements.fetch(5) }
      let(:write_v) { statements.fetch(6) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_x, :target).fetch(0) }
      let(:integer_node) { children(write_x, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_y, :target).fetch(0) }
      let(:local_variable_read_node) { children(write_y, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_x2, :target).fetch(0) }
      let(:nil_node) { children(write_x2, :value).fetch(0) }
      let(:local_variable_target_node5) { children(write_z, :target).fetch(0) }
      let(:local_variable_read_node2) { children(write_z, :value).fetch(0) }
      let(:local_variable_read_node3) { children(conditional, :predicate).fetch(0) }
      let(:write_node) { children(conditional, :statements).fetch(0) }
      let(:local_variable_target_node6) { children(write_node, :target).fetch(0) }
      let(:integer_node2) { children(write_node, :value).fetch(0) }
      let(:local_variable_target_node7) { children(write_v, :target).fetch(0) }
      let(:local_variable_read_node4) { children(write_v, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(7)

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
        expect(y_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(y_definition)).to be_empty

        expect(z_definition[:kind]).to eq(:variable_definition)
        expect(z_definition[:line]).to be_nil
        expect(z_definition[:fields].compact.size).to eq(2)
        expect(z_definition[:fields].fetch(:name)).to eq(:z)
        expect(z_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(z_definition)).to be_empty

        expect(u_definition[:kind]).to eq(:variable_definition)
        expect(u_definition[:line]).to be_nil
        expect(u_definition[:fields].compact.size).to eq(2)
        expect(u_definition[:fields].fetch(:name)).to eq(:u)
        expect(u_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(u_definition)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(v_definition)).to be_empty
        expect(statements.size).to eq(7)

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(1)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(1)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(2)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_x[:blocks][:value][:reachable]).to be_nil
        expect(children(write_x, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_y[:kind]).to eq(:write)
        expect(write_y[:line]).to eql(3)
        expect(write_y[:fields].compact).to be_empty
        expect(populated_blocks(write_y).keys).to contain_exactly(:target, :value)
        expect(write_y[:blocks][:target][:reachable]).to be_nil
        expect(children(write_y, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(3)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_y[:blocks][:value][:reachable]).to be_nil
        expect(children(write_y, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(3)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_x2[:kind]).to eq(:write)
        expect(write_x2[:line]).to eql(4)
        expect(write_x2[:fields].compact).to be_empty
        expect(populated_blocks(write_x2).keys).to contain_exactly(:target, :value)
        expect(write_x2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x2, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(4)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_x2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_x2, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(4)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_z[:kind]).to eq(:write)
        expect(write_z[:line]).to eql(5)
        expect(write_z[:fields].compact).to be_empty
        expect(populated_blocks(write_z).keys).to contain_exactly(:target, :value)
        expect(write_z[:blocks][:target][:reachable]).to be_nil
        expect(children(write_z, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(5)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(z_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_z[:blocks][:value][:reachable]).to be_nil
        expect(children(write_z, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(5)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(6)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(conditional).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(conditional[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional, :predicate).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(6)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(conditional[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional, :statements).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(6)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(6)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(6)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional, :subsequent).size).to eq(0)

        expect(write_v[:kind]).to eq(:write)
        expect(write_v[:line]).to eql(7)
        expect(write_v[:fields].compact).to be_empty
        expect(populated_blocks(write_v).keys).to contain_exactly(:target, :value)
        expect(write_v[:blocks][:target][:reachable]).to be_nil
        expect(children(write_v, :target).size).to eq(1)

        expect(local_variable_target_node7[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node7[:line]).to eql(7)
        expect(local_variable_target_node7[:fields].compact.size).to eq(1)
        expect(local_variable_target_node7[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node7)).to be_empty
        expect(write_v[:blocks][:value][:reachable]).to be_nil
        expect(children(write_v, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(7)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
      end
    end

    context "with a local variable assigned in the condition of a when and read in its body and after the case" do
      let(:source) { <<~RUBY }
        t = true
        case t
        when (x = 1) then y = x
        end
        z = x
      RUBY

      let(:t_definition) { variable_definitions.fetch(1) }
      let(:x_definition) { variable_definitions.fetch(2) }
      let(:y_definition) { variable_definitions.fetch(3) }
      let(:z_definition) { variable_definitions.fetch(4) }
      let(:write_t) { statements.fetch(0) }
      let(:case_node) { statements.fetch(1) }
      let(:when_node) { children(case_node, :conditions).fetch(0) }
      let(:write_z) { statements.fetch(2) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_read_node) { children(case_node, :predicate).fetch(0) }
      let(:write_node) { children(when_node, :statements).fetch(0) }
      let(:local_variable_target_node2) { children(write_node, :target).fetch(0) }
      let(:local_variable_read_node2) { children(write_node, :value).fetch(0) }
      let(:call_node) { children(when_node, :conditions).fetch(0) }
      let(:statements_node) { children(call_node, :receiver).fetch(0) }
      let(:write_node2) { children(statements_node, :body).fetch(0) }
      let(:local_variable_target_node3) { children(write_node2, :target).fetch(0) }
      let(:integer_node) { children(write_node2, :value).fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:case_subject_node) { children(argument_node, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_z, :target).fetch(0) }
      let(:local_variable_read_node3) { children(write_z, :value).fetch(0) }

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
        expect(z_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(z_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(1)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(1)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(case_node[:kind]).to eq(:case)
        expect(case_node[:line]).to eql(2)
        expect(case_node[:fields].compact.size).to eq(1)
        expect(case_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(case_node).keys).to contain_exactly(:predicate, :conditions)
        expect(case_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(case_node, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(children(case_node, :conditions).size).to eq(1)

        expect(when_node[:kind]).to eq(:when)
        expect(when_node[:line]).to eql(3)
        expect(when_node[:fields].compact).to be_empty
        expect(populated_blocks(when_node).keys).to contain_exactly(:statements, :conditions)
        expect(when_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(when_node, :statements).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(3)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(3)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(3)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(children(when_node, :conditions).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(3)
        expect(call_node[:fields].compact.size).to eq(5)
        expect(call_node[:fields].fetch(:failure_class)).to eq(:NoMethodError)
        expect(call_node[:fields].fetch(:name)).to eq(:===)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(statements_node[:kind]).to eq(:statements)
        expect(statements_node[:line]).to eql(3)
        expect(statements_node[:fields].compact.size).to eq(1)
        expect(statements_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(statements_node).keys).to contain_exactly(:body)
        expect(statements_node[:blocks][:body][:reachable]).to be_nil
        expect(children(statements_node, :body).size).to eq(1)

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(3)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(3)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(3)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(3)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(case_subject_node[:kind]).to eq(:case_subject)
        expect(case_subject_node[:line]).to eql(3)
        expect(case_subject_node[:fields].compact).to be_empty
        expect(populated_blocks(case_subject_node)).to be_empty

        expect(write_z[:kind]).to eq(:write)
        expect(write_z[:line]).to eql(5)
        expect(write_z[:fields].compact).to be_empty
        expect(populated_blocks(write_z).keys).to contain_exactly(:target, :value)
        expect(write_z[:blocks][:target][:reachable]).to be_nil
        expect(children(write_z, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(5)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(z_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_z[:blocks][:value][:reachable]).to be_nil
        expect(children(write_z, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(5)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
      end
    end

    context "with local variables read in and after loops that assign, break and skip with next" do
      let(:source) { <<~RUBY }
        t = true
        x = nil
        while t
          y = x
          x = 1
        end
        z = x
        p = nil
        while t
          p = 1
          break
        end
        q = p
        r = 1
        while t
          r = nil
          next
        end
        s = r
      RUBY

      let(:t_definition) { variable_definitions.fetch(1) }
      let(:x_definition) { variable_definitions.fetch(2) }
      let(:y_definition) { variable_definitions.fetch(3) }
      let(:z_definition) { variable_definitions.fetch(4) }
      let(:p_definition) { variable_definitions.fetch(5) }
      let(:while_node) { statements.fetch(5) }
      let(:q_definition) { variable_definitions.fetch(6) }
      let(:r_definition) { variable_definitions.fetch(7) }
      let(:while_node2) { statements.fetch(8) }
      let(:s_definition) { variable_definitions.fetch(8) }
      let(:write_t) { statements.fetch(0) }
      let(:write_x) { statements.fetch(1) }
      let(:while_node3) { statements.fetch(2) }
      let(:write_z) { statements.fetch(3) }
      let(:write_p) { statements.fetch(4) }
      let(:write_q) { statements.fetch(6) }
      let(:write_r) { statements.fetch(7) }
      let(:write_s) { statements.fetch(9) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_x, :target).fetch(0) }
      let(:nil_node) { children(write_x, :value).fetch(0) }
      let(:local_variable_read_node) { children(while_node3, :predicate).fetch(0) }
      let(:write_node) { children(while_node3, :statements).fetch(0) }
      let(:local_variable_target_node3) { children(write_node, :target).fetch(0) }
      let(:local_variable_read_node2) { children(write_node, :value).fetch(0) }
      let(:write_node2) { children(while_node3, :statements).fetch(1) }
      let(:local_variable_target_node4) { children(write_node2, :target).fetch(0) }
      let(:integer_node) { children(write_node2, :value).fetch(0) }
      let(:local_variable_target_node5) { children(write_z, :target).fetch(0) }
      let(:local_variable_read_node3) { children(write_z, :value).fetch(0) }
      let(:local_variable_target_node6) { children(write_p, :target).fetch(0) }
      let(:nil_node2) { children(write_p, :value).fetch(0) }
      let(:local_variable_read_node4) { children(while_node, :predicate).fetch(0) }
      let(:write_node3) { children(while_node, :statements).fetch(0) }
      let(:local_variable_target_node7) { children(write_node3, :target).fetch(0) }
      let(:integer_node2) { children(write_node3, :value).fetch(0) }
      let(:break_node) { children(while_node, :statements).fetch(1) }
      let(:local_variable_target_node8) { children(write_q, :target).fetch(0) }
      let(:local_variable_read_node5) { children(write_q, :value).fetch(0) }
      let(:local_variable_target_node9) { children(write_r, :target).fetch(0) }
      let(:integer_node3) { children(write_r, :value).fetch(0) }
      let(:local_variable_read_node6) { children(while_node2, :predicate).fetch(0) }
      let(:write_node4) { children(while_node2, :statements).fetch(0) }
      let(:local_variable_target_node10) { children(write_node4, :target).fetch(0) }
      let(:nil_node3) { children(write_node4, :value).fetch(0) }
      let(:next_node) { children(while_node2, :statements).fetch(1) }
      let(:local_variable_target_node11) { children(write_s, :target).fetch(0) }
      let(:local_variable_read_node7) { children(write_s, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(9)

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
        expect(z_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(z_definition)).to be_empty

        expect(p_definition[:kind]).to eq(:variable_definition)
        expect(p_definition[:line]).to be_nil
        expect(p_definition[:fields].compact.size).to eq(2)
        expect(p_definition[:fields].fetch(:name)).to eq(:p)
        expect(p_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(p_definition)).to be_empty

        expect(q_definition[:kind]).to eq(:variable_definition)
        expect(q_definition[:line]).to be_nil
        expect(q_definition[:fields].compact.size).to eq(2)
        expect(q_definition[:fields].fetch(:name)).to eq(:q)
        expect(q_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(q_definition)).to be_empty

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
        expect(s_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(s_definition)).to be_empty
        expect(statements.size).to eq(10)

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(1)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(1)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(2)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_x[:blocks][:value][:reachable]).to be_nil
        expect(children(write_x, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(2)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(while_node3[:kind]).to eq(:while)
        expect(while_node3[:line]).to eql(3)
        expect(while_node3[:fields].compact.size).to eq(2)
        expect(while_node3[:fields].fetch(:begin_modifier)).to be(false)
        expect(while_node3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(while_node3).keys).to contain_exactly(:predicate, :statements)
        expect(while_node3[:blocks][:predicate][:reachable]).to be_nil
        expect(children(while_node3, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(3)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(while_node3[:blocks][:statements][:reachable]).to be(true)
        expect(children(while_node3, :statements).size).to eq(2)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(4)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(4)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(4)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(5)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(5)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_z[:kind]).to eq(:write)
        expect(write_z[:line]).to eql(7)
        expect(write_z[:fields].compact).to be_empty
        expect(populated_blocks(write_z).keys).to contain_exactly(:target, :value)
        expect(write_z[:blocks][:target][:reachable]).to be_nil
        expect(children(write_z, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(7)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(z_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_z[:blocks][:value][:reachable]).to be_nil
        expect(children(write_z, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(7)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(write_p[:kind]).to eq(:write)
        expect(write_p[:line]).to eql(8)
        expect(write_p[:fields].compact).to be_empty
        expect(populated_blocks(write_p).keys).to contain_exactly(:target, :value)
        expect(write_p[:blocks][:target][:reachable]).to be_nil
        expect(children(write_p, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(8)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(p_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(write_p[:blocks][:value][:reachable]).to be_nil
        expect(children(write_p, :value).size).to eq(1)

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(8)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty

        expect(while_node[:kind]).to eq(:while)
        expect(while_node[:line]).to eql(9)
        expect(while_node[:fields].compact.size).to eq(2)
        expect(while_node[:fields].fetch(:begin_modifier)).to be(false)
        expect(while_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(while_node).keys).to contain_exactly(:predicate, :statements)
        expect(while_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(while_node, :predicate).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(9)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(while_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(while_node, :statements).size).to eq(2)

        expect(write_node3[:kind]).to eq(:write)
        expect(write_node3[:line]).to eql(10)
        expect(write_node3[:fields].compact).to be_empty
        expect(populated_blocks(write_node3).keys).to contain_exactly(:target, :value)
        expect(write_node3[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node3, :target).size).to eq(1)

        expect(local_variable_target_node7[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node7[:line]).to eql(10)
        expect(local_variable_target_node7[:fields].compact.size).to eq(1)
        expect(local_variable_target_node7[:fields].fetch(:variable)).to eql(p_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node7)).to be_empty
        expect(write_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node3, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(10)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(break_node[:kind]).to eq(:break)
        expect(break_node[:line]).to eql(11)
        expect(break_node[:fields].compact.size).to eq(1)
        expect(break_node[:fields].fetch(:target)).to eql(while_node.fetch(:id))
        expect(populated_blocks(break_node)).to be_empty

        expect(write_q[:kind]).to eq(:write)
        expect(write_q[:line]).to eql(13)
        expect(write_q[:fields].compact).to be_empty
        expect(populated_blocks(write_q).keys).to contain_exactly(:target, :value)
        expect(write_q[:blocks][:target][:reachable]).to be_nil
        expect(children(write_q, :target).size).to eq(1)

        expect(local_variable_target_node8[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node8[:line]).to eql(13)
        expect(local_variable_target_node8[:fields].compact.size).to eq(1)
        expect(local_variable_target_node8[:fields].fetch(:variable)).to eql(q_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node8)).to be_empty
        expect(write_q[:blocks][:value][:reachable]).to be_nil
        expect(children(write_q, :value).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(13)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(p_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node5)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(14)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node9[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node9[:line]).to eql(14)
        expect(local_variable_target_node9[:fields].compact.size).to eq(1)
        expect(local_variable_target_node9[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node9)).to be_empty
        expect(write_r[:blocks][:value][:reachable]).to be_nil
        expect(children(write_r, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(14)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(while_node2[:kind]).to eq(:while)
        expect(while_node2[:line]).to eql(15)
        expect(while_node2[:fields].compact.size).to eq(2)
        expect(while_node2[:fields].fetch(:begin_modifier)).to be(false)
        expect(while_node2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(while_node2).keys).to contain_exactly(:predicate, :statements)
        expect(while_node2[:blocks][:predicate][:reachable]).to be_nil
        expect(children(while_node2, :predicate).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(15)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(while_node2[:blocks][:statements][:reachable]).to be(true)
        expect(children(while_node2, :statements).size).to eq(2)

        expect(write_node4[:kind]).to eq(:write)
        expect(write_node4[:line]).to eql(16)
        expect(write_node4[:fields].compact).to be_empty
        expect(populated_blocks(write_node4).keys).to contain_exactly(:target, :value)
        expect(write_node4[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node4, :target).size).to eq(1)

        expect(local_variable_target_node10[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node10[:line]).to eql(16)
        expect(local_variable_target_node10[:fields].compact.size).to eq(1)
        expect(local_variable_target_node10[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node10)).to be_empty
        expect(write_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node4, :value).size).to eq(1)

        expect(nil_node3[:kind]).to eq(:nil)
        expect(nil_node3[:line]).to eql(16)
        expect(nil_node3[:fields].compact).to be_empty
        expect(populated_blocks(nil_node3)).to be_empty

        expect(next_node[:kind]).to eq(:next)
        expect(next_node[:line]).to eql(17)
        expect(next_node[:fields].compact.size).to eq(1)
        expect(next_node[:fields].fetch(:target)).to eql(while_node2.fetch(:id))
        expect(populated_blocks(next_node)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(19)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node11[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node11[:line]).to eql(19)
        expect(local_variable_target_node11[:fields].compact.size).to eq(1)
        expect(local_variable_target_node11[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node11)).to be_empty
        expect(write_s[:blocks][:value][:reachable]).to be_nil
        expect(children(write_s, :value).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(19)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node7)).to be_empty
      end
    end

    context "with local variables read after && and || whose right sides assign nil and then break" do
      let(:source) { <<~RUBY }
        t = true
        x = 1
        while t
          t && (x = nil; break)
          y = x
          t || (x = nil; break)
          z = x
        end
      RUBY

      let(:t_definition) { variable_definitions.fetch(1) }
      let(:x_definition) { variable_definitions.fetch(2) }
      let(:while_node) { statements.fetch(2) }
      let(:y_definition) { variable_definitions.fetch(3) }
      let(:z_definition) { variable_definitions.fetch(4) }
      let(:write_t) { statements.fetch(0) }
      let(:write_x) { statements.fetch(1) }
      let(:and_node) { children(while_node, :statements).fetch(0) }
      let(:write_y) { children(while_node, :statements).fetch(1) }
      let(:or_node) { children(while_node, :statements).fetch(2) }
      let(:write_z) { children(while_node, :statements).fetch(3) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_x, :target).fetch(0) }
      let(:integer_node) { children(write_x, :value).fetch(0) }
      let(:local_variable_read_node) { children(while_node, :predicate).fetch(0) }
      let(:local_variable_read_node2) { children(and_node, :left).fetch(0) }
      let(:write_node) { children(and_node, :right).fetch(0) }
      let(:local_variable_target_node3) { children(write_node, :target).fetch(0) }
      let(:nil_node) { children(write_node, :value).fetch(0) }
      let(:break_node) { children(and_node, :right).fetch(1) }
      let(:local_variable_target_node4) { children(write_y, :target).fetch(0) }
      let(:local_variable_read_node3) { children(write_y, :value).fetch(0) }
      let(:local_variable_read_node4) { children(or_node, :left).fetch(0) }
      let(:write_node2) { children(or_node, :right).fetch(0) }
      let(:local_variable_target_node5) { children(write_node2, :target).fetch(0) }
      let(:nil_node2) { children(write_node2, :value).fetch(0) }
      let(:break_node2) { children(or_node, :right).fetch(1) }
      let(:local_variable_target_node6) { children(write_z, :target).fetch(0) }
      let(:local_variable_read_node5) { children(write_z, :value).fetch(0) }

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
        expect(y_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(y_definition)).to be_empty

        expect(z_definition[:kind]).to eq(:variable_definition)
        expect(z_definition[:line]).to be_nil
        expect(z_definition[:fields].compact.size).to eq(2)
        expect(z_definition[:fields].fetch(:name)).to eq(:z)
        expect(z_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(z_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(1)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(1)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(2)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_x[:blocks][:value][:reachable]).to be_nil
        expect(children(write_x, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(while_node[:kind]).to eq(:while)
        expect(while_node[:line]).to eql(3)
        expect(while_node[:fields].compact.size).to eq(2)
        expect(while_node[:fields].fetch(:begin_modifier)).to be(false)
        expect(while_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(while_node).keys).to contain_exactly(:predicate, :statements)
        expect(while_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(while_node, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(3)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(while_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(while_node, :statements).size).to eq(4)

        expect(and_node[:kind]).to eq(:and)
        expect(and_node[:line]).to eql(4)
        expect(and_node[:fields].compact.size).to eq(1)
        expect(and_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(and_node).keys).to contain_exactly(:left, :right)
        expect(and_node[:blocks][:left][:reachable]).to be_nil
        expect(children(and_node, :left).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(4)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(and_node[:blocks][:right][:reachable]).to be(true)
        expect(children(and_node, :right).size).to eq(2)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(4)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(4)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(4)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(break_node[:kind]).to eq(:break)
        expect(break_node[:line]).to eql(4)
        expect(break_node[:fields].compact.size).to eq(1)
        expect(break_node[:fields].fetch(:target)).to eql(while_node.fetch(:id))
        expect(populated_blocks(break_node)).to be_empty

        expect(write_y[:kind]).to eq(:write)
        expect(write_y[:line]).to eql(5)
        expect(write_y[:fields].compact).to be_empty
        expect(populated_blocks(write_y).keys).to contain_exactly(:target, :value)
        expect(write_y[:blocks][:target][:reachable]).to be_nil
        expect(children(write_y, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(5)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_y[:blocks][:value][:reachable]).to be_nil
        expect(children(write_y, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(5)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(or_node[:kind]).to eq(:or)
        expect(or_node[:line]).to eql(6)
        expect(or_node[:fields].compact.size).to eq(1)
        expect(or_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(or_node).keys).to contain_exactly(:left, :right)
        expect(or_node[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node, :left).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(6)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(or_node[:blocks][:right][:reachable]).to be(true)
        expect(children(or_node, :right).size).to eq(2)

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(6)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(6)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(6)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty

        expect(break_node2[:kind]).to eq(:break)
        expect(break_node2[:line]).to eql(6)
        expect(break_node2[:fields].compact.size).to eq(1)
        expect(break_node2[:fields].fetch(:target)).to eql(while_node.fetch(:id))
        expect(populated_blocks(break_node2)).to be_empty

        expect(write_z[:kind]).to eq(:write)
        expect(write_z[:line]).to eql(7)
        expect(write_z[:fields].compact).to be_empty
        expect(populated_blocks(write_z).keys).to contain_exactly(:target, :value)
        expect(write_z[:blocks][:target][:reachable]).to be_nil
        expect(children(write_z, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(7)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(z_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(write_z[:blocks][:value][:reachable]).to be_nil
        expect(children(write_z, :value).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(7)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
      end
    end

    context "with a local variable read after an && whose right side returns and then assigns nil" do
      let(:source) { <<~RUBY }
        #{prelude}def m(t)
          x = 1
          t && (return 0; x = nil)
          y = x
        end
        m(true)
      RUBY

      let(:m_method) { statements.fetch(2) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(4) }
      let(:t_definition) { children(m_method_scope, :variables).fetch(1) }
      let(:x_definition) { children(m_method_scope, :variables).fetch(2) }
      let(:y_definition) { children(m_method_scope, :variables).fetch(3) }
      let(:write_x) { children(m_method_scope, :body).fetch(0) }
      let(:and_node) { children(m_method_scope, :body).fetch(1) }
      let(:write_y) { children(m_method_scope, :body).fetch(2) }
      let(:m_call) { statements.fetch(3) }
      let(:parameter_node) { children(m_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_x, :target).fetch(0) }
      let(:integer_node) { children(write_x, :value).fetch(0) }
      let(:local_variable_read_node) { children(and_node, :left).fetch(0) }
      let(:return_node) { children(and_node, :right).fetch(0) }
      let(:integer_node2) { children(return_node, :value).fetch(0) }
      let(:write_node) { children(and_node, :right).fetch(1) }
      let(:local_variable_target_node2) { children(write_node, :target).fetch(0) }
      let(:nil_node) { children(write_node, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_y, :target).fetch(0) }
      let(:local_variable_read_node2) { children(write_y, :value).fetch(0) }
      let(:argument_node) { children(m_call, :arguments).fetch(0) }
      let(:true_kind_node) { children(argument_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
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
        expect(parameter_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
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

        expect(t_definition[:kind]).to eq(:variable_definition)
        expect(t_definition[:line]).to be_nil
        expect(t_definition[:fields].compact.size).to eq(2)
        expect(t_definition[:fields].fetch(:name)).to eq(:t)
        expect(t_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(t_definition)).to be_empty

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
        expect(y_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(y_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(children(m_method_scope, :body).size).to eq(3)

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

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(and_node[:kind]).to eq(:and)
        expect(and_node[:line]).to eql(7)
        expect(and_node[:fields].compact.size).to eq(1)
        expect(and_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(and_node).keys).to contain_exactly(:left, :right)
        expect(and_node[:blocks][:left][:reachable]).to be_nil
        expect(children(and_node, :left).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(7)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(and_node[:blocks][:right][:reachable]).to be(true)
        expect(children(and_node, :right).size).to eq(2)

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(7)
        expect(return_node[:fields].compact.size).to eq(1)
        expect(return_node[:fields].fetch(:target)).to eql(m_method.fetch(:id))
        expect(populated_blocks(return_node).keys).to contain_exactly(:value)
        expect(return_node[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(7)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(7)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(7)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(7)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_y[:kind]).to eq(:write)
        expect(write_y[:line]).to eql(8)
        expect(write_y[:fields].compact).to be_empty
        expect(populated_blocks(write_y).keys).to contain_exactly(:target, :value)
        expect(write_y[:blocks][:target][:reachable]).to be_nil
        expect(children(write_y, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(8)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_y[:blocks][:value][:reachable]).to be_nil
        expect(children(write_y, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(8)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(m_call[:kind]).to eq(:call)
        expect(m_call[:line]).to eql(10)
        expect(m_call[:fields].compact.size).to eq(6)
        expect(m_call[:fields].fetch(:name)).to eq(:m)
        expect(m_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(m_call[:fields].fetch(:forwarding)).to be(false)
        expect(m_call[:fields].fetch(:attribute_write)).to be(false)
        expect(m_call[:fields].fetch(:callee)).to eql(m_method.fetch(:id))
        expect(m_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(m_call).keys).to contain_exactly(:arguments)
        expect(m_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(m_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(10)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(10)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty
      end
    end

    context "with a local variable read after an if whose condition assigns nil and whose branches both return" do
      let(:source) { <<~RUBY }
        #{prelude}def n(t)
          x = 1
          if (x = nil; t) then return 0 else return 1 end
          y = x
        end
        n(true)
      RUBY

      let(:n_method) { statements.fetch(2) }
      let(:n_method_scope) { children(n_method, :body).fetch(0) }
      let(:return_value) { children(n_method_scope, :variables).fetch(4) }
      let(:t_definition) { children(n_method_scope, :variables).fetch(1) }
      let(:x_definition) { children(n_method_scope, :variables).fetch(2) }
      let(:y_definition) { children(n_method_scope, :variables).fetch(3) }
      let(:write_x) { children(n_method_scope, :body).fetch(0) }
      let(:conditional) { children(n_method_scope, :body).fetch(1) }
      let(:write_y) { children(n_method_scope, :body).fetch(2) }
      let(:n_call) { statements.fetch(3) }
      let(:parameter_node) { children(n_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node) { children(n_method_scope, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_x, :target).fetch(0) }
      let(:integer_node) { children(write_x, :value).fetch(0) }
      let(:return_node) { children(conditional, :statements).fetch(0) }
      let(:integer_node2) { children(return_node, :value).fetch(0) }
      let(:return_node2) { children(conditional, :subsequent).fetch(0) }
      let(:integer_node3) { children(return_node2, :value).fetch(0) }
      let(:write_node) { children(conditional, :predicate).fetch(0) }
      let(:local_variable_target_node2) { children(write_node, :target).fetch(0) }
      let(:nil_node) { children(write_node, :value).fetch(0) }
      let(:local_variable_read_node) { children(conditional, :predicate).fetch(1) }
      let(:local_variable_target_node3) { children(write_y, :target).fetch(0) }
      let(:local_variable_read_node2) { children(write_y, :value).fetch(0) }
      let(:argument_node) { children(n_call, :arguments).fetch(0) }
      let(:true_kind_node) { children(argument_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.drop(2).size).to eq(2)

        expect(n_method[:kind]).to eq(:method_definition)
        expect(n_method[:line]).to eql(5)
        expect(n_method[:fields].compact.size).to eq(4)
        expect(n_method[:fields].fetch(:name)).to eq(:n)
        expect(n_method[:fields].fetch(:kind)).to eq(:def)
        expect(n_method[:fields].fetch(:forwarding)).to be(false)
        expect(n_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(n_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(n_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(n_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(5)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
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

        expect(t_definition[:kind]).to eq(:variable_definition)
        expect(t_definition[:line]).to be_nil
        expect(t_definition[:fields].compact.size).to eq(2)
        expect(t_definition[:fields].fetch(:name)).to eq(:t)
        expect(t_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(t_definition)).to be_empty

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
        expect(y_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(y_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(children(n_method_scope, :body).size).to eq(3)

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

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(7)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(conditional).keys).to contain_exactly(:statements, :subsequent, :predicate)
        expect(conditional[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional, :statements).size).to eq(1)

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(7)
        expect(return_node[:fields].compact.size).to eq(1)
        expect(return_node[:fields].fetch(:target)).to eql(n_method.fetch(:id))
        expect(populated_blocks(return_node).keys).to contain_exactly(:value)
        expect(return_node[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(7)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional, :subsequent).size).to eq(1)

        expect(return_node2[:kind]).to eq(:return)
        expect(return_node2[:line]).to eql(7)
        expect(return_node2[:fields].compact.size).to eq(1)
        expect(return_node2[:fields].fetch(:target)).to eql(n_method.fetch(:id))
        expect(populated_blocks(return_node2).keys).to contain_exactly(:value)
        expect(return_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node2, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(7)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
        expect(children(conditional, :predicate).size).to eq(2)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(7)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(7)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(7)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(7)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_y[:kind]).to eq(:write)
        expect(write_y[:line]).to eql(8)
        expect(write_y[:fields].compact).to be_empty
        expect(populated_blocks(write_y).keys).to contain_exactly(:target, :value)
        expect(write_y[:blocks][:target][:reachable]).to be_nil
        expect(children(write_y, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(8)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_y[:blocks][:value][:reachable]).to be_nil
        expect(children(write_y, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(8)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(n_call[:kind]).to eq(:call)
        expect(n_call[:line]).to eql(10)
        expect(n_call[:fields].compact.size).to eq(6)
        expect(n_call[:fields].fetch(:name)).to eq(:n)
        expect(n_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(n_call[:fields].fetch(:forwarding)).to be(false)
        expect(n_call[:fields].fetch(:attribute_write)).to be(false)
        expect(n_call[:fields].fetch(:callee)).to eql(n_method.fetch(:id))
        expect(n_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(n_call).keys).to contain_exactly(:arguments)
        expect(n_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(n_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(10)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(10)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty
      end
    end

    context "with a local variable assigned a value that never ends and then read" do
      let(:source) { <<~RUBY }
        #{prelude}def m
          y = (nil || (return 1); 2)
          z = y
        end
        r = m
      RUBY

      let(:m_method) { statements.fetch(2) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(3) }
      let(:y_definition) { children(m_method_scope, :variables).fetch(1) }
      let(:z_definition) { children(m_method_scope, :variables).fetch(2) }
      let(:r_definition) { variable_definitions.fetch(1) }
      let(:write_y) { children(m_method_scope, :body).fetch(0) }
      let(:write_z) { children(m_method_scope, :body).fetch(1) }
      let(:write_r) { statements.fetch(3) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_y, :target).fetch(0) }
      let(:or_node) { children(write_y, :value).fetch(0) }
      let(:nil_node) { children(or_node, :left).fetch(0) }
      let(:return_node) { children(or_node, :right).fetch(0) }
      let(:integer_node) { children(return_node, :value).fetch(0) }
      let(:integer_node2) { children(write_y, :value).fetch(1) }
      let(:local_variable_target_node2) { children(write_z, :target).fetch(0) }
      let(:local_variable_read_node) { children(write_z, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_r, :target).fetch(0) }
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
        expect(r_definition[:fields].fetch(:type)).to eq(:Int32)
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

        expect(y_definition[:kind]).to eq(:variable_definition)
        expect(y_definition[:line]).to be_nil
        expect(y_definition[:fields].compact.size).to eq(2)
        expect(y_definition[:fields].fetch(:name)).to eq(:y)
        expect(y_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(y_definition)).to be_empty

        expect(z_definition[:kind]).to eq(:variable_definition)
        expect(z_definition[:line]).to be_nil
        expect(z_definition[:fields].compact.size).to eq(2)
        expect(z_definition[:fields].fetch(:name)).to eq(:z)
        expect(z_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(z_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(children(m_method_scope, :body).size).to eq(2)

        expect(write_y[:kind]).to eq(:write)
        expect(write_y[:line]).to eql(6)
        expect(write_y[:fields].compact).to be_empty
        expect(populated_blocks(write_y).keys).to contain_exactly(:target, :value)
        expect(write_y[:blocks][:target][:reachable]).to be_nil
        expect(children(write_y, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(6)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_y[:blocks][:value][:reachable]).to be_nil
        expect(children(write_y, :value).size).to eq(2)

        expect(or_node[:kind]).to eq(:or)
        expect(or_node[:line]).to eql(6)
        expect(or_node[:fields].compact.size).to eq(1)
        expect(or_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(or_node).keys).to contain_exactly(:left, :right)
        expect(or_node[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node, :left).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(6)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty
        expect(or_node[:blocks][:right][:reachable]).to be(true)
        expect(children(or_node, :right).size).to eq(1)

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(6)
        expect(return_node[:fields].compact.size).to eq(1)
        expect(return_node[:fields].fetch(:target)).to eql(m_method.fetch(:id))
        expect(populated_blocks(return_node).keys).to contain_exactly(:value)
        expect(return_node[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(6)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(write_z[:kind]).to eq(:write)
        expect(write_z[:line]).to eql(7)
        expect(write_z[:fields].compact).to be_empty
        expect(populated_blocks(write_z).keys).to contain_exactly(:target, :value)
        expect(write_z[:blocks][:target][:reachable]).to be_nil
        expect(children(write_z, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(7)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(z_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_z[:blocks][:value][:reachable]).to be_nil
        expect(children(write_z, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(7)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(9)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(9)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_r[:blocks][:value][:reachable]).to be_nil
        expect(children(write_r, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(9)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:m)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(m_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node)).to be_empty
      end
    end
  end
end
