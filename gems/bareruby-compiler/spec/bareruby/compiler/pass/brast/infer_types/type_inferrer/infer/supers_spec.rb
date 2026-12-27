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

    context "with a super in a default value that passes its own parameter and the one after it" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          def m(a, x = 7, y = 8) = 9
        end
        class Integer
          def m(a, x = super, y = 5) = x
        end
        5.m(1)
      RUBY

      let(:super_node) { nodes_of_kind(tree, :super).fetch(0) }
      let(:reads) { nodes_of_kind(super_node, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[Int32 nil nil]) }
      it { expect(super_node[:fields].fetch(:type)).to eq(:Int32) }
    end

    context "with a super in a default value that passes keyword parameters whose default values are literals" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          def m(x = 7, i: 1, f: 1.5, s: :a, t: true, u: false, n: nil) = 9
        end
        class Integer
          def m(x = super, i: 1, f: 1.5, s: :a, t: true, u: false, n: nil) = x
        end
        5.m
      RUBY

      let(:super_node) { nodes_of_kind(tree, :super).fetch(0) }
      let(:reads) { nodes_of_kind(super_node, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil Int32 Float Symbol Bool Bool nil]) }
    end

    context "with a super in a default value that passes parameters whose default values are not assigned first" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          def m(x = 7, y = 8, k: 1, s: 2, c: 3) = 9
        end
        ONE = 1
        class Integer
          def m(x = super, y = 1, k: ONE, s: "a", c: k) = x
        end
        5.m
      RUBY

      let(:super_node) { nodes_of_kind(tree, :super).fetch(0) }
      let(:reads) { nodes_of_kind(super_node, :local_variable_read) }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil nil nil nil nil]) }
    end

    context "with a super in the default value of a keyword parameter before one whose default value is a literal" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          def m(j: 7, k: 8) = 9
        end
        class Integer
          def m(j: super, k: 1) = j
        end
        5.m
      RUBY

      let(:super_node) { nodes_of_kind(tree, :super).fetch(0) }
      let(:reads) { nodes_of_kind(super_node, :local_variable_read) }
      let(:variables) { nodes_of_kind(tree, :variable_definition).select { it[:fields].fetch(:name) == :k } }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[nil Int32]) }
      it { expect(variables.filter_map { it[:fields].fetch(:type) }.uniq).to eq(%i[Int32]) }
    end

    context "with super without arguments, with arguments and with a module, from classes three deep" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.k(a, b = 1) = b
          def self.t = h
          def self.h = 1
          def self.j = 1
        end
        class B < A
          def self.k(a, b = 2.5) = super
          def self.h = 2.5
          def self.t = super
        end
        class C < B
          def self.k(a) = super(a)
        end
        module M
          def j = super()
        end
        class D < A
          extend M
        end
        x = B.k(1)
        y = C.k(1)
        z = D.j
        w = B.t
      RUBY

      let(:a_class) { statements.fetch(2) }
      let(:a_class_scope) { children(a_class, :body).fetch(0) }
      let(:k_method) { children(a_class_scope, :body).fetch(0) }
      let(:k_method_scope) { children(k_method, :body).fetch(0) }
      let(:return_value) { children(k_method_scope, :variables).fetch(3) }
      let(:self_definition2) { children(a_class_scope, :variables).fetch(0) }
      let(:a_definition) { children(k_method_scope, :variables).fetch(1) }
      let(:b_definition) { children(k_method_scope, :variables).fetch(2) }
      let(:k_method2) { children(a_class_scope, :body).fetch(1) }
      let(:k_method2_scope) { children(k_method2, :body).fetch(0) }
      let(:return_value2) { children(k_method2_scope, :variables).fetch(3) }
      let(:a_definition2) { children(k_method2_scope, :variables).fetch(1) }
      let(:b_definition2) { children(k_method2_scope, :variables).fetch(2) }
      let(:t_method) { children(a_class_scope, :body).fetch(2) }
      let(:t_method_scope) { children(t_method, :body).fetch(0) }
      let(:return_value3) { children(t_method_scope, :variables).fetch(1) }
      let(:b_class) { statements.fetch(3) }
      let(:b_class_scope) { children(b_class, :body).fetch(0) }
      let(:h_method) { children(b_class_scope, :body).fetch(2) }
      let(:h_method2) { children(a_class_scope, :body).fetch(3) }
      let(:h_method2_scope) { children(h_method2, :body).fetch(0) }
      let(:return_value4) { children(h_method2_scope, :variables).fetch(1) }
      let(:j_method) { children(a_class_scope, :body).fetch(4) }
      let(:j_method_scope) { children(j_method, :body).fetch(0) }
      let(:return_value5) { children(j_method_scope, :variables).fetch(1) }
      let(:k_method3) { children(b_class_scope, :body).fetch(0) }
      let(:k_method3_scope) { children(k_method3, :body).fetch(0) }
      let(:return_value6) { children(k_method3_scope, :variables).fetch(3) }
      let(:self_definition3) { children(b_class_scope, :variables).fetch(0) }
      let(:a_definition3) { children(k_method3_scope, :variables).fetch(1) }
      let(:b_definition3) { children(k_method3_scope, :variables).fetch(2) }
      let(:return_value7) { children(k_method3_scope, :variables).fetch(4) }
      let(:k_method4) { children(b_class_scope, :body).fetch(1) }
      let(:k_method4_scope) { children(k_method4, :body).fetch(0) }
      let(:return_value8) { children(k_method4_scope, :variables).fetch(3) }
      let(:a_definition4) { children(k_method4_scope, :variables).fetch(1) }
      let(:b_definition4) { children(k_method4_scope, :variables).fetch(2) }
      let(:return_value9) { children(k_method4_scope, :variables).fetch(4) }
      let(:h_method_scope) { children(h_method, :body).fetch(0) }
      let(:return_value10) { children(h_method_scope, :variables).fetch(1) }
      let(:t_method2) { children(b_class_scope, :body).fetch(3) }
      let(:t_method2_scope) { children(t_method2, :body).fetch(0) }
      let(:return_value11) { children(t_method2_scope, :variables).fetch(1) }
      let(:return_value12) { children(t_method2_scope, :variables).fetch(2) }
      let(:c_class) { statements.fetch(4) }
      let(:c_class_scope) { children(c_class, :body).fetch(0) }
      let(:k_method5) { children(c_class_scope, :body).fetch(0) }
      let(:k_method5_scope) { children(k_method5, :body).fetch(0) }
      let(:return_value13) { children(k_method5_scope, :variables).fetch(2) }
      let(:self_definition4) { children(c_class_scope, :variables).fetch(0) }
      let(:a_definition5) { children(k_method5_scope, :variables).fetch(1) }
      let(:return_value14) { children(k_method5_scope, :variables).fetch(3) }
      let(:m_module) { statements.fetch(5) }
      let(:m_module_scope) { children(m_module, :body).fetch(0) }
      let(:j_method2) { children(m_module_scope, :body).fetch(0) }
      let(:j_method2_scope) { children(j_method2, :body).fetch(0) }
      let(:return_value15) { children(j_method2_scope, :variables).fetch(1) }
      let(:return_value16) { children(j_method2_scope, :variables).fetch(2) }
      let(:x_definition) { variable_definitions.fetch(1) }
      let(:y_definition) { variable_definitions.fetch(2) }
      let(:z_definition) { variable_definitions.fetch(3) }
      let(:w_definition) { variable_definitions.fetch(4) }
      let(:super_node) { children(k_method3_scope, :body).fetch(0) }
      let(:super_node2) { children(k_method4_scope, :body).fetch(0) }
      let(:d_class) { statements.fetch(6) }
      let(:write_x) { statements.fetch(7) }
      let(:k_call) { children(write_x, :value).fetch(0) }
      let(:write_y) { statements.fetch(8) }
      let(:k_call2) { children(write_y, :value).fetch(0) }
      let(:write_z) { statements.fetch(9) }
      let(:write_w) { statements.fetch(10) }
      let(:constant_read_node) { children(a_class, :constant_path).fetch(0) }
      let(:local_variable_read_node) { children(k_method, :receiver).fetch(0) }
      let(:parameter_node) { children(k_method, :positional_parameters).fetch(0) }
      let(:parameter_node2) { children(k_method, :positional_parameters).fetch(1) }
      let(:integer_node) { children(parameter_node2, :value).fetch(0) }
      let(:variable_definition_node) { children(k_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(k_method_scope, :body).fetch(0) }
      let(:local_variable_read_node3) { children(k_method2, :receiver).fetch(0) }
      let(:parameter_node3) { children(k_method2, :positional_parameters).fetch(0) }
      let(:parameter_node4) { children(k_method2, :positional_parameters).fetch(1) }
      let(:integer_node2) { children(parameter_node4, :value).fetch(0) }
      let(:variable_definition_node2) { children(k_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node4) { children(k_method2_scope, :body).fetch(0) }
      let(:local_variable_read_node5) { children(t_method, :receiver).fetch(0) }
      let(:variable_definition_node3) { children(t_method_scope, :variables).fetch(0) }
      let(:call_node) { children(t_method_scope, :body).fetch(0) }
      let(:local_variable_read_node6) { children(h_method2, :receiver).fetch(0) }
      let(:variable_definition_node4) { children(h_method2_scope, :variables).fetch(0) }
      let(:integer_node3) { children(h_method2_scope, :body).fetch(0) }
      let(:local_variable_read_node7) { children(j_method, :receiver).fetch(0) }
      let(:variable_definition_node5) { children(j_method_scope, :variables).fetch(0) }
      let(:integer_node4) { children(j_method_scope, :body).fetch(0) }
      let(:constant_read_node2) { children(b_class, :constant_path).fetch(0) }
      let(:k_method3_block_names) { %i[receiver positional_parameters block_parameter body] }
      let(:local_variable_read_node8) { children(k_method3, :receiver).fetch(0) }
      let(:parameter_node5) { children(k_method3, :positional_parameters).fetch(0) }
      let(:parameter_node6) { children(k_method3, :positional_parameters).fetch(1) }
      let(:float_node) { children(parameter_node6, :value).fetch(0) }
      let(:parameter_node7) { children(k_method3, :block_parameter).fetch(0) }
      let(:variable_definition_node6) { children(k_method3_scope, :variables).fetch(0) }
      let(:argument_node) { children(super_node, :arguments).fetch(0) }
      let(:local_variable_read_node9) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(super_node, :arguments).fetch(1) }
      let(:local_variable_read_node10) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_read_node11) { children(k_method4, :receiver).fetch(0) }
      let(:parameter_node8) { children(k_method4, :positional_parameters).fetch(0) }
      let(:parameter_node9) { children(k_method4, :positional_parameters).fetch(1) }
      let(:float_node2) { children(parameter_node9, :value).fetch(0) }
      let(:parameter_node10) { children(k_method4, :block_parameter).fetch(0) }
      let(:variable_definition_node7) { children(k_method4_scope, :variables).fetch(0) }
      let(:argument_node3) { children(super_node2, :arguments).fetch(0) }
      let(:local_variable_read_node12) { children(argument_node3, :value).fetch(0) }
      let(:argument_node4) { children(super_node2, :arguments).fetch(1) }
      let(:local_variable_read_node13) { children(argument_node4, :value).fetch(0) }
      let(:local_variable_read_node14) { children(h_method, :receiver).fetch(0) }
      let(:variable_definition_node8) { children(h_method_scope, :variables).fetch(0) }
      let(:float_node3) { children(h_method_scope, :body).fetch(0) }
      let(:local_variable_read_node15) { children(t_method2, :receiver).fetch(0) }
      let(:parameter_node11) { children(t_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node9) { children(t_method2_scope, :variables).fetch(0) }
      let(:super_node3) { children(t_method2_scope, :body).fetch(0) }
      let(:constant_read_node3) { children(c_class, :constant_path).fetch(0) }
      let(:local_variable_read_node16) { children(k_method5, :receiver).fetch(0) }
      let(:parameter_node12) { children(k_method5, :positional_parameters).fetch(0) }
      let(:parameter_node13) { children(k_method5, :block_parameter).fetch(0) }
      let(:variable_definition_node10) { children(k_method5_scope, :variables).fetch(0) }
      let(:super_node4) { children(k_method5_scope, :body).fetch(0) }
      let(:argument_node5) { children(super_node4, :arguments).fetch(0) }
      let(:local_variable_read_node17) { children(argument_node5, :value).fetch(0) }
      let(:constant_read_node4) { children(m_module, :constant_path).fetch(0) }
      let(:variable_definition_node11) { children(m_module_scope, :variables).fetch(0) }
      let(:parameter_node14) { children(j_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node12) { children(j_method2_scope, :variables).fetch(0) }
      let(:super_node5) { children(j_method2_scope, :body).fetch(0) }
      let(:constant_read_node5) { children(d_class, :constant_path).fetch(0) }
      let(:scope_node) { children(d_class, :body).fetch(0) }
      let(:variable_definition_node13) { children(scope_node, :variables).fetch(0) }
      let(:nil_node) { children(scope_node, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_x, :target).fetch(0) }
      let(:constant_read_node6) { children(k_call, :receiver).fetch(0) }
      let(:argument_node6) { children(k_call, :arguments).fetch(0) }
      let(:integer_node5) { children(argument_node6, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_y, :target).fetch(0) }
      let(:constant_read_node7) { children(k_call2, :receiver).fetch(0) }
      let(:argument_node7) { children(k_call2, :arguments).fetch(0) }
      let(:integer_node6) { children(argument_node7, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_z, :target).fetch(0) }
      let(:call_node2) { children(write_z, :value).fetch(0) }
      let(:constant_read_node8) { children(call_node2, :receiver).fetch(0) }
      let(:local_variable_target_node4) { children(write_w, :target).fetch(0) }
      let(:call_node3) { children(write_w, :value).fetch(0) }
      let(:constant_read_node9) { children(call_node3, :receiver).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(5)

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
        expect(x_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(x_definition)).to be_empty

        expect(y_definition[:kind]).to eq(:variable_definition)
        expect(y_definition[:line]).to be_nil
        expect(y_definition[:fields].compact.size).to eq(2)
        expect(y_definition[:fields].fetch(:name)).to eq(:y)
        expect(y_definition[:fields].fetch(:type)).to eq(:Float)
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
        expect(w_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(w_definition)).to be_empty
        expect(statements.drop(2).size).to eq(9)

        expect(a_class[:kind]).to eq(:class)
        expect(a_class[:line]).to eql(5)
        expect(a_class[:fields].compact.size).to eq(1)
        expect(a_class[:fields].fetch(:ancestors)).to eq(%i[A Object BasicObject])
        expect(populated_blocks(a_class).keys).to contain_exactly(:constant_path, :body)
        expect(a_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(a_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(a_class, :body).size).to eq(1)

        expect(a_class_scope[:kind]).to eq(:scope)
        expect(a_class_scope[:line]).to eql(5)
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
        expect(children(a_class_scope, :body).size).to eq(5)

        expect(k_method[:kind]).to eq(:method_definition)
        expect(k_method[:line]).to eql(6)
        expect(k_method[:fields].compact.size).to eq(4)
        expect(k_method[:fields].fetch(:name)).to eq(:k)
        expect(k_method[:fields].fetch(:kind)).to eq(:def)
        expect(k_method[:fields].fetch(:forwarding)).to be(false)
        expect(k_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(k_method).keys).to contain_exactly(:receiver, :positional_parameters, :body)
        expect(k_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(k_method, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(k_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(k_method, :positional_parameters).size).to eq(2)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(6)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(parameter_node2).keys).to contain_exactly(:value)
        expect(parameter_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node2, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(children(k_method, :body).size).to eq(1)

        expect(k_method_scope[:kind]).to eq(:scope)
        expect(k_method_scope[:line]).to eql(6)
        expect(k_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(k_method_scope).keys).to contain_exactly(:variables, :body)
        expect(k_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(k_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:B>")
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

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value)).to be_empty
        expect(k_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(k_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(6)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(k_method2[:kind]).to eq(:method_definition)
        expect(k_method2[:line]).to eql(6)
        expect(k_method2[:fields].compact.size).to eq(4)
        expect(k_method2[:fields].fetch(:name)).to eq(:k)
        expect(k_method2[:fields].fetch(:kind)).to eq(:def)
        expect(k_method2[:fields].fetch(:forwarding)).to be(false)
        expect(k_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(k_method2).keys).to contain_exactly(:receiver, :positional_parameters, :body)
        expect(k_method2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(k_method2, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(6)
        expect(local_variable_read_node3[:fields].compact.size).to eq(1)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(k_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(k_method2, :positional_parameters).size).to eq(2)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(6)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(6)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(b_definition2.fetch(:id))
        expect(populated_blocks(parameter_node4).keys).to contain_exactly(:value)
        expect(parameter_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node4, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(6)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(children(k_method2, :body).size).to eq(1)

        expect(k_method2_scope[:kind]).to eq(:scope)
        expect(k_method2_scope[:line]).to eql(6)
        expect(k_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(k_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(k_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(k_method2_scope, :variables).size).to eq(4)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:C>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(a_definition2[:kind]).to eq(:variable_definition)
        expect(a_definition2[:line]).to be_nil
        expect(a_definition2[:fields].compact.size).to eq(2)
        expect(a_definition2[:fields].fetch(:name)).to eq(:a)
        expect(a_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition2)).to be_empty

        expect(b_definition2[:kind]).to eq(:variable_definition)
        expect(b_definition2[:line]).to be_nil
        expect(b_definition2[:fields].compact.size).to eq(2)
        expect(b_definition2[:fields].fetch(:name)).to eq(:b)
        expect(b_definition2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(b_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value2)).to be_empty
        expect(k_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(k_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(6)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(b_definition2.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(t_method[:kind]).to eq(:method_definition)
        expect(t_method[:line]).to eql(7)
        expect(t_method[:fields].compact.size).to eq(4)
        expect(t_method[:fields].fetch(:name)).to eq(:t)
        expect(t_method[:fields].fetch(:kind)).to eq(:def)
        expect(t_method[:fields].fetch(:forwarding)).to be(false)
        expect(t_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(t_method).keys).to contain_exactly(:receiver, :body)
        expect(t_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(t_method, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(7)
        expect(local_variable_read_node5[:fields].compact.size).to eq(1)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(t_method[:blocks][:body][:reachable]).to be_nil
        expect(children(t_method, :body).size).to eq(1)

        expect(t_method_scope[:kind]).to eq(:scope)
        expect(t_method_scope[:line]).to eql(7)
        expect(t_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(t_method_scope).keys).to contain_exactly(:variables, :body)
        expect(t_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(t_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value3)).to be_empty
        expect(t_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(t_method_scope, :body).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(7)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:h)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(h_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(call_node)).to be_empty

        expect(h_method2[:kind]).to eq(:method_definition)
        expect(h_method2[:line]).to eql(8)
        expect(h_method2[:fields].compact.size).to eq(4)
        expect(h_method2[:fields].fetch(:name)).to eq(:h)
        expect(h_method2[:fields].fetch(:kind)).to eq(:def)
        expect(h_method2[:fields].fetch(:forwarding)).to be(false)
        expect(h_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(h_method2).keys).to contain_exactly(:receiver, :body)
        expect(h_method2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(h_method2, :receiver).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(8)
        expect(local_variable_read_node6[:fields].compact.size).to eq(1)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(h_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(h_method2, :body).size).to eq(1)

        expect(h_method2_scope[:kind]).to eq(:scope)
        expect(h_method2_scope[:line]).to eql(8)
        expect(h_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(h_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(h_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(h_method2_scope, :variables).size).to eq(2)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(1)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact).to be_empty
        expect(populated_blocks(return_value4)).to be_empty
        expect(h_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(h_method2_scope, :body).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(8)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(j_method[:kind]).to eq(:method_definition)
        expect(j_method[:line]).to eql(9)
        expect(j_method[:fields].compact.size).to eq(4)
        expect(j_method[:fields].fetch(:name)).to eq(:j)
        expect(j_method[:fields].fetch(:kind)).to eq(:def)
        expect(j_method[:fields].fetch(:forwarding)).to be(false)
        expect(j_method[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(j_method).keys).to contain_exactly(:receiver, :body)
        expect(j_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(j_method, :receiver).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(9)
        expect(local_variable_read_node7[:fields].compact.size).to eq(1)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(j_method[:blocks][:body][:reachable]).to be_nil
        expect(children(j_method, :body).size).to eq(1)

        expect(j_method_scope[:kind]).to eq(:scope)
        expect(j_method_scope[:line]).to eql(9)
        expect(j_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(j_method_scope).keys).to contain_exactly(:variables, :body)
        expect(j_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(j_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:D>")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value5)).to be_empty
        expect(j_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(j_method_scope, :body).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(9)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(b_class[:kind]).to eq(:class)
        expect(b_class[:line]).to eql(11)
        expect(b_class[:fields].compact.size).to eq(1)
        expect(b_class[:fields].fetch(:ancestors)).to eq(%i[B A Object BasicObject])
        expect(populated_blocks(b_class).keys).to contain_exactly(:constant_path, :body)
        expect(b_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(b_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(11)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(b_class, :body).size).to eq(1)

        expect(b_class_scope[:kind]).to eq(:scope)
        expect(b_class_scope[:line]).to eql(11)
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
        expect(children(b_class_scope, :body).size).to eq(4)

        expect(k_method3[:kind]).to eq(:method_definition)
        expect(k_method3[:line]).to eql(12)
        expect(k_method3[:fields].compact.size).to eq(4)
        expect(k_method3[:fields].fetch(:name)).to eq(:k)
        expect(k_method3[:fields].fetch(:kind)).to eq(:def)
        expect(k_method3[:fields].fetch(:forwarding)).to be(false)
        expect(k_method3[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(k_method3).keys).to contain_exactly(*k_method3_block_names)
        expect(k_method3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(k_method3, :receiver).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(12)
        expect(local_variable_read_node8[:fields].compact.size).to eq(1)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node8)).to be_empty
        expect(k_method3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(k_method3, :positional_parameters).size).to eq(2)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(12)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(a_definition3.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to eql(12)
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(b_definition3.fetch(:id))
        expect(populated_blocks(parameter_node6).keys).to contain_exactly(:value)
        expect(parameter_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node6, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(12)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node)).to be_empty
        expect(k_method3[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(k_method3, :block_parameter).size).to eq(1)

        expect(parameter_node7[:kind]).to eq(:parameter)
        expect(parameter_node7[:line]).to be_nil
        expect(parameter_node7[:fields].compact.size).to eq(1)
        expect(parameter_node7[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(parameter_node7)).to be_empty
        expect(children(k_method3, :body).size).to eq(1)

        expect(k_method3_scope[:kind]).to eq(:scope)
        expect(k_method3_scope[:line]).to eql(12)
        expect(k_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(k_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(k_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(k_method3_scope, :variables).size).to eq(5)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(a_definition3[:kind]).to eq(:variable_definition)
        expect(a_definition3[:line]).to be_nil
        expect(a_definition3[:fields].compact.size).to eq(2)
        expect(a_definition3[:fields].fetch(:name)).to eq(:a)
        expect(a_definition3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition3)).to be_empty

        expect(b_definition3[:kind]).to eq(:variable_definition)
        expect(b_definition3[:line]).to be_nil
        expect(b_definition3[:fields].compact.size).to eq(2)
        expect(b_definition3[:fields].fetch(:name)).to eq(:b)
        expect(b_definition3[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(b_definition3)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value6)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value7)).to be_empty
        expect(children(k_method3_scope, :body).size).to eq(1)

        expect(super_node[:kind]).to eq(:super)
        expect(super_node[:line]).to eql(12)
        expect(super_node[:fields].compact.size).to eq(3)
        expect(super_node[:fields].fetch(:forwarding)).to be(false)
        expect(super_node[:fields].fetch(:callee)).to eql(k_method.fetch(:id))
        expect(super_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(super_node).keys).to contain_exactly(:arguments)
        expect(super_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(super_node, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(12)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(12)
        expect(local_variable_read_node9[:fields].compact.size).to eq(2)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(a_definition3.fetch(:id))
        expect(local_variable_read_node9[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node9)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(12)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node10[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node10[:line]).to eql(12)
        expect(local_variable_read_node10[:fields].compact.size).to eq(2)
        expect(local_variable_read_node10[:fields].fetch(:variable)).to eql(b_definition3.fetch(:id))
        expect(local_variable_read_node10[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node10)).to be_empty

        expect(k_method4[:kind]).to eq(:method_definition)
        expect(k_method4[:line]).to eql(12)
        expect(k_method4[:fields].compact.size).to eq(4)
        expect(k_method4[:fields].fetch(:name)).to eq(:k)
        expect(k_method4[:fields].fetch(:kind)).to eq(:def)
        expect(k_method4[:fields].fetch(:forwarding)).to be(false)
        expect(k_method4[:fields].fetch(:return_variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(k_method4).keys).to contain_exactly(*k_method3_block_names)
        expect(k_method4[:blocks][:receiver][:reachable]).to be_nil
        expect(children(k_method4, :receiver).size).to eq(1)

        expect(local_variable_read_node11[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node11[:line]).to eql(12)
        expect(local_variable_read_node11[:fields].compact.size).to eq(1)
        expect(local_variable_read_node11[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node11)).to be_empty
        expect(k_method4[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(k_method4, :positional_parameters).size).to eq(2)

        expect(parameter_node8[:kind]).to eq(:parameter)
        expect(parameter_node8[:line]).to eql(12)
        expect(parameter_node8[:fields].compact.size).to eq(1)
        expect(parameter_node8[:fields].fetch(:variable)).to eql(a_definition4.fetch(:id))
        expect(populated_blocks(parameter_node8)).to be_empty

        expect(parameter_node9[:kind]).to eq(:parameter)
        expect(parameter_node9[:line]).to eql(12)
        expect(parameter_node9[:fields].compact.size).to eq(1)
        expect(parameter_node9[:fields].fetch(:variable)).to eql(b_definition4.fetch(:id))
        expect(populated_blocks(parameter_node9).keys).to contain_exactly(:value)
        expect(parameter_node9[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node9, :value).size).to eq(1)

        expect(float_node2[:kind]).to eq(:float)
        expect(float_node2[:line]).to eql(12)
        expect(float_node2[:fields].compact.size).to eq(1)
        expect(float_node2[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node2)).to be_empty
        expect(k_method4[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(k_method4, :block_parameter).size).to eq(1)

        expect(parameter_node10[:kind]).to eq(:parameter)
        expect(parameter_node10[:line]).to be_nil
        expect(parameter_node10[:fields].compact.size).to eq(1)
        expect(parameter_node10[:fields].fetch(:variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(parameter_node10)).to be_empty
        expect(children(k_method4, :body).size).to eq(1)

        expect(k_method4_scope[:kind]).to eq(:scope)
        expect(k_method4_scope[:line]).to eql(12)
        expect(k_method4_scope[:fields].compact).to be_empty
        expect(populated_blocks(k_method4_scope).keys).to contain_exactly(:variables, :body)
        expect(k_method4_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(k_method4_scope, :variables).size).to eq(5)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"#<Class:C>")
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(a_definition4[:kind]).to eq(:variable_definition)
        expect(a_definition4[:line]).to be_nil
        expect(a_definition4[:fields].compact.size).to eq(2)
        expect(a_definition4[:fields].fetch(:name)).to eq(:a)
        expect(a_definition4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition4)).to be_empty

        expect(b_definition4[:kind]).to eq(:variable_definition)
        expect(b_definition4[:line]).to be_nil
        expect(b_definition4[:fields].compact.size).to eq(2)
        expect(b_definition4[:fields].fetch(:name)).to eq(:b)
        expect(b_definition4[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(b_definition4)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value8)).to be_empty

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact.size).to eq(1)
        expect(return_value9[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value9)).to be_empty
        expect(children(k_method4_scope, :body).size).to eq(1)

        expect(super_node2[:kind]).to eq(:super)
        expect(super_node2[:line]).to eql(12)
        expect(super_node2[:fields].compact.size).to eq(3)
        expect(super_node2[:fields].fetch(:forwarding)).to be(false)
        expect(super_node2[:fields].fetch(:callee)).to eql(k_method2.fetch(:id))
        expect(super_node2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(super_node2).keys).to contain_exactly(:arguments)
        expect(super_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(super_node2, :arguments).size).to eq(2)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(12)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node12[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node12[:line]).to eql(12)
        expect(local_variable_read_node12[:fields].compact.size).to eq(2)
        expect(local_variable_read_node12[:fields].fetch(:variable)).to eql(a_definition4.fetch(:id))
        expect(local_variable_read_node12[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node12)).to be_empty

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(12)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(b_definition2.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(local_variable_read_node13[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node13[:line]).to eql(12)
        expect(local_variable_read_node13[:fields].compact.size).to eq(2)
        expect(local_variable_read_node13[:fields].fetch(:variable)).to eql(b_definition4.fetch(:id))
        expect(local_variable_read_node13[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node13)).to be_empty

        expect(h_method[:kind]).to eq(:method_definition)
        expect(h_method[:line]).to eql(13)
        expect(h_method[:fields].compact.size).to eq(4)
        expect(h_method[:fields].fetch(:name)).to eq(:h)
        expect(h_method[:fields].fetch(:kind)).to eq(:def)
        expect(h_method[:fields].fetch(:forwarding)).to be(false)
        expect(h_method[:fields].fetch(:return_variable)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(h_method).keys).to contain_exactly(:receiver, :body)
        expect(h_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(h_method, :receiver).size).to eq(1)

        expect(local_variable_read_node14[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node14[:line]).to eql(13)
        expect(local_variable_read_node14[:fields].compact.size).to eq(1)
        expect(local_variable_read_node14[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node14)).to be_empty
        expect(h_method[:blocks][:body][:reachable]).to be_nil
        expect(children(h_method, :body).size).to eq(1)

        expect(h_method_scope[:kind]).to eq(:scope)
        expect(h_method_scope[:line]).to eql(13)
        expect(h_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(h_method_scope).keys).to contain_exactly(:variables, :body)
        expect(h_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(h_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(populated_blocks(variable_definition_node8)).to be_empty

        expect(return_value10[:kind]).to eq(:variable_definition)
        expect(return_value10[:line]).to be_nil
        expect(return_value10[:fields].compact.size).to eq(1)
        expect(return_value10[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value10)).to be_empty
        expect(h_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(h_method_scope, :body).size).to eq(1)

        expect(float_node3[:kind]).to eq(:float)
        expect(float_node3[:line]).to eql(13)
        expect(float_node3[:fields].compact.size).to eq(1)
        expect(float_node3[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node3)).to be_empty

        expect(t_method2[:kind]).to eq(:method_definition)
        expect(t_method2[:line]).to eql(14)
        expect(t_method2[:fields].compact.size).to eq(4)
        expect(t_method2[:fields].fetch(:name)).to eq(:t)
        expect(t_method2[:fields].fetch(:kind)).to eq(:def)
        expect(t_method2[:fields].fetch(:forwarding)).to be(false)
        expect(t_method2[:fields].fetch(:return_variable)).to eql(return_value11.fetch(:id))
        expect(populated_blocks(t_method2).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(t_method2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(t_method2, :receiver).size).to eq(1)

        expect(local_variable_read_node15[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node15[:line]).to eql(14)
        expect(local_variable_read_node15[:fields].compact.size).to eq(1)
        expect(local_variable_read_node15[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node15)).to be_empty
        expect(t_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(t_method2, :block_parameter).size).to eq(1)

        expect(parameter_node11[:kind]).to eq(:parameter)
        expect(parameter_node11[:line]).to be_nil
        expect(parameter_node11[:fields].compact.size).to eq(1)
        expect(parameter_node11[:fields].fetch(:variable)).to eql(return_value12.fetch(:id))
        expect(populated_blocks(parameter_node11)).to be_empty
        expect(t_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(t_method2, :body).size).to eq(1)

        expect(t_method2_scope[:kind]).to eq(:scope)
        expect(t_method2_scope[:line]).to eql(14)
        expect(t_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(t_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(t_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(t_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node9[:kind]).to eq(:variable_definition)
        expect(variable_definition_node9[:line]).to be_nil
        expect(variable_definition_node9[:fields].compact.size).to eq(2)
        expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node9[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(populated_blocks(variable_definition_node9)).to be_empty

        expect(return_value11[:kind]).to eq(:variable_definition)
        expect(return_value11[:line]).to be_nil
        expect(return_value11[:fields].compact.size).to eq(1)
        expect(return_value11[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value11)).to be_empty

        expect(return_value12[:kind]).to eq(:variable_definition)
        expect(return_value12[:line]).to be_nil
        expect(return_value12[:fields].compact.size).to eq(1)
        expect(return_value12[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value12)).to be_empty
        expect(t_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(t_method2_scope, :body).size).to eq(1)

        expect(super_node3[:kind]).to eq(:super)
        expect(super_node3[:line]).to eql(14)
        expect(super_node3[:fields].compact.size).to eq(3)
        expect(super_node3[:fields].fetch(:forwarding)).to be(false)
        expect(super_node3[:fields].fetch(:callee)).to eql(t_method.fetch(:id))
        expect(super_node3[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(super_node3)).to be_empty

        expect(c_class[:kind]).to eq(:class)
        expect(c_class[:line]).to eql(16)
        expect(c_class[:fields].compact.size).to eq(1)
        expect(c_class[:fields].fetch(:ancestors)).to eq(%i[C B A Object BasicObject])
        expect(populated_blocks(c_class).keys).to contain_exactly(:constant_path, :body)
        expect(c_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(c_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(16)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:C)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(children(c_class, :body).size).to eq(1)

        expect(c_class_scope[:kind]).to eq(:scope)
        expect(c_class_scope[:line]).to eql(16)
        expect(c_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(c_class_scope).keys).to contain_exactly(:variables, :body)
        expect(c_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(c_class_scope, :variables).size).to eq(1)

        expect(self_definition4[:kind]).to eq(:variable_definition)
        expect(self_definition4[:line]).to be_nil
        expect(self_definition4[:fields].compact.size).to eq(2)
        expect(self_definition4[:fields].fetch(:name)).to eq(:self)
        expect(self_definition4[:fields].fetch(:type)).to eq(:"#<Class:C>")
        expect(populated_blocks(self_definition4)).to be_empty
        expect(children(c_class_scope, :body).size).to eq(1)

        expect(k_method5[:kind]).to eq(:method_definition)
        expect(k_method5[:line]).to eql(17)
        expect(k_method5[:fields].compact.size).to eq(4)
        expect(k_method5[:fields].fetch(:name)).to eq(:k)
        expect(k_method5[:fields].fetch(:kind)).to eq(:def)
        expect(k_method5[:fields].fetch(:forwarding)).to be(false)
        expect(k_method5[:fields].fetch(:return_variable)).to eql(return_value13.fetch(:id))
        expect(populated_blocks(k_method5).keys).to contain_exactly(*k_method3_block_names)
        expect(k_method5[:blocks][:receiver][:reachable]).to be_nil
        expect(children(k_method5, :receiver).size).to eq(1)

        expect(local_variable_read_node16[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node16[:line]).to eql(17)
        expect(local_variable_read_node16[:fields].compact.size).to eq(1)
        expect(local_variable_read_node16[:fields].fetch(:variable)).to eql(self_definition4.fetch(:id))
        expect(populated_blocks(local_variable_read_node16)).to be_empty
        expect(k_method5[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(k_method5, :positional_parameters).size).to eq(1)

        expect(parameter_node12[:kind]).to eq(:parameter)
        expect(parameter_node12[:line]).to eql(17)
        expect(parameter_node12[:fields].compact.size).to eq(1)
        expect(parameter_node12[:fields].fetch(:variable)).to eql(a_definition5.fetch(:id))
        expect(populated_blocks(parameter_node12)).to be_empty
        expect(k_method5[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(k_method5, :block_parameter).size).to eq(1)

        expect(parameter_node13[:kind]).to eq(:parameter)
        expect(parameter_node13[:line]).to be_nil
        expect(parameter_node13[:fields].compact.size).to eq(1)
        expect(parameter_node13[:fields].fetch(:variable)).to eql(return_value14.fetch(:id))
        expect(populated_blocks(parameter_node13)).to be_empty
        expect(children(k_method5, :body).size).to eq(1)

        expect(k_method5_scope[:kind]).to eq(:scope)
        expect(k_method5_scope[:line]).to eql(17)
        expect(k_method5_scope[:fields].compact).to be_empty
        expect(populated_blocks(k_method5_scope).keys).to contain_exactly(:variables, :body)
        expect(k_method5_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(k_method5_scope, :variables).size).to eq(4)

        expect(variable_definition_node10[:kind]).to eq(:variable_definition)
        expect(variable_definition_node10[:line]).to be_nil
        expect(variable_definition_node10[:fields].compact.size).to eq(2)
        expect(variable_definition_node10[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node10[:fields].fetch(:type)).to eq(:"#<Class:C>")
        expect(populated_blocks(variable_definition_node10)).to be_empty

        expect(a_definition5[:kind]).to eq(:variable_definition)
        expect(a_definition5[:line]).to be_nil
        expect(a_definition5[:fields].compact.size).to eq(2)
        expect(a_definition5[:fields].fetch(:name)).to eq(:a)
        expect(a_definition5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition5)).to be_empty

        expect(return_value13[:kind]).to eq(:variable_definition)
        expect(return_value13[:line]).to be_nil
        expect(return_value13[:fields].compact.size).to eq(1)
        expect(return_value13[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value13)).to be_empty

        expect(return_value14[:kind]).to eq(:variable_definition)
        expect(return_value14[:line]).to be_nil
        expect(return_value14[:fields].compact.size).to eq(1)
        expect(return_value14[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value14)).to be_empty
        expect(children(k_method5_scope, :body).size).to eq(1)

        expect(super_node4[:kind]).to eq(:super)
        expect(super_node4[:line]).to eql(17)
        expect(super_node4[:fields].compact.size).to eq(3)
        expect(super_node4[:fields].fetch(:forwarding)).to be(false)
        expect(super_node4[:fields].fetch(:callee)).to eql(k_method4.fetch(:id))
        expect(super_node4[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(super_node4).keys).to contain_exactly(:arguments)
        expect(super_node4[:blocks][:arguments][:reachable]).to be_nil
        expect(children(super_node4, :arguments).size).to eq(1)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(17)
        expect(argument_node5[:fields].compact.size).to eq(1)
        expect(argument_node5[:fields].fetch(:parameter)).to eql(a_definition4.fetch(:id))
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(local_variable_read_node17[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node17[:line]).to eql(17)
        expect(local_variable_read_node17[:fields].compact.size).to eq(2)
        expect(local_variable_read_node17[:fields].fetch(:variable)).to eql(a_definition5.fetch(:id))
        expect(local_variable_read_node17[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node17)).to be_empty

        expect(m_module[:kind]).to eq(:module)
        expect(m_module[:line]).to eql(19)
        expect(m_module[:fields].compact).to be_empty
        expect(populated_blocks(m_module).keys).to contain_exactly(:constant_path, :body)
        expect(m_module[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(m_module, :constant_path).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(19)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:M)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(children(m_module, :body).size).to eq(1)

        expect(m_module_scope[:kind]).to eq(:scope)
        expect(m_module_scope[:line]).to eql(19)
        expect(m_module_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_module_scope).keys).to contain_exactly(:variables, :body)
        expect(m_module_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_module_scope, :variables).size).to eq(1)

        expect(variable_definition_node11[:kind]).to eq(:variable_definition)
        expect(variable_definition_node11[:line]).to be_nil
        expect(variable_definition_node11[:fields].compact.size).to eq(2)
        expect(variable_definition_node11[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node11[:fields].fetch(:type)).to eq(:"#<Class:M>")
        expect(populated_blocks(variable_definition_node11)).to be_empty
        expect(children(m_module_scope, :body).size).to eq(1)

        expect(j_method2[:kind]).to eq(:method_definition)
        expect(j_method2[:line]).to eql(20)
        expect(j_method2[:fields].compact.size).to eq(4)
        expect(j_method2[:fields].fetch(:name)).to eq(:j)
        expect(j_method2[:fields].fetch(:kind)).to eq(:def)
        expect(j_method2[:fields].fetch(:forwarding)).to be(false)
        expect(j_method2[:fields].fetch(:return_variable)).to eql(return_value15.fetch(:id))
        expect(populated_blocks(j_method2).keys).to contain_exactly(:block_parameter, :body)
        expect(j_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(j_method2, :block_parameter).size).to eq(1)

        expect(parameter_node14[:kind]).to eq(:parameter)
        expect(parameter_node14[:line]).to be_nil
        expect(parameter_node14[:fields].compact.size).to eq(1)
        expect(parameter_node14[:fields].fetch(:variable)).to eql(return_value16.fetch(:id))
        expect(populated_blocks(parameter_node14)).to be_empty
        expect(j_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(j_method2, :body).size).to eq(1)

        expect(j_method2_scope[:kind]).to eq(:scope)
        expect(j_method2_scope[:line]).to eql(20)
        expect(j_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(j_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(j_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(j_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node12[:kind]).to eq(:variable_definition)
        expect(variable_definition_node12[:line]).to be_nil
        expect(variable_definition_node12[:fields].compact.size).to eq(2)
        expect(variable_definition_node12[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node12[:fields].fetch(:type)).to eq(:"#<Class:D>")
        expect(populated_blocks(variable_definition_node12)).to be_empty

        expect(return_value15[:kind]).to eq(:variable_definition)
        expect(return_value15[:line]).to be_nil
        expect(return_value15[:fields].compact.size).to eq(1)
        expect(return_value15[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value15)).to be_empty

        expect(return_value16[:kind]).to eq(:variable_definition)
        expect(return_value16[:line]).to be_nil
        expect(return_value16[:fields].compact.size).to eq(1)
        expect(return_value16[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value16)).to be_empty
        expect(j_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(j_method2_scope, :body).size).to eq(1)

        expect(super_node5[:kind]).to eq(:super)
        expect(super_node5[:line]).to eql(20)
        expect(super_node5[:fields].compact.size).to eq(3)
        expect(super_node5[:fields].fetch(:forwarding)).to be(false)
        expect(super_node5[:fields].fetch(:callee)).to eql(j_method.fetch(:id))
        expect(super_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(super_node5)).to be_empty

        expect(d_class[:kind]).to eq(:class)
        expect(d_class[:line]).to eql(22)
        expect(d_class[:fields].compact.size).to eq(2)
        expect(d_class[:fields].fetch(:type)).to eq(:nil)
        expect(d_class[:fields].fetch(:ancestors)).to eq(%i[D A Object BasicObject])
        expect(populated_blocks(d_class).keys).to contain_exactly(:constant_path, :body)
        expect(d_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(d_class, :constant_path).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(22)
        expect(constant_read_node5[:fields].compact.size).to eq(2)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:D)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node5)).to be_empty
        expect(d_class[:blocks][:body][:reachable]).to be_nil
        expect(children(d_class, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(22)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables, :body)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node13[:kind]).to eq(:variable_definition)
        expect(variable_definition_node13[:line]).to be_nil
        expect(variable_definition_node13[:fields].compact.size).to eq(2)
        expect(variable_definition_node13[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node13[:fields].fetch(:type)).to eq(:"#<Class:D>")
        expect(populated_blocks(variable_definition_node13)).to be_empty
        expect(scope_node[:blocks][:body][:reachable]).to be_nil
        expect(children(scope_node, :body).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(23)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(25)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(25)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_x, :value).size).to eq(1)

        expect(k_call[:kind]).to eq(:call)
        expect(k_call[:line]).to eql(25)
        expect(k_call[:fields].compact.size).to eq(6)
        expect(k_call[:fields].fetch(:name)).to eq(:k)
        expect(k_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(k_call[:fields].fetch(:forwarding)).to be(false)
        expect(k_call[:fields].fetch(:attribute_write)).to be(false)
        expect(k_call[:fields].fetch(:callee)).to eql(k_method3.fetch(:id))
        expect(k_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(k_call).keys).to contain_exactly(:receiver, :arguments)
        expect(k_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(k_call, :receiver).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(25)
        expect(constant_read_node6[:fields].compact.size).to eq(4)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node6[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(constant_read_node6[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node6)).to be_empty
        expect(k_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(k_call, :arguments).size).to eq(1)

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(25)
        expect(argument_node6[:fields].compact.size).to eq(1)
        expect(argument_node6[:fields].fetch(:parameter)).to eql(a_definition3.fetch(:id))
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(25)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(write_y[:kind]).to eq(:write)
        expect(write_y[:line]).to eql(26)
        expect(write_y[:fields].compact).to be_empty
        expect(populated_blocks(write_y).keys).to contain_exactly(:target, :value)
        expect(write_y[:blocks][:target][:reachable]).to be_nil
        expect(children(write_y, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(26)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_y, :value).size).to eq(1)

        expect(k_call2[:kind]).to eq(:call)
        expect(k_call2[:line]).to eql(26)
        expect(k_call2[:fields].compact.size).to eq(6)
        expect(k_call2[:fields].fetch(:name)).to eq(:k)
        expect(k_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(k_call2[:fields].fetch(:forwarding)).to be(false)
        expect(k_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(k_call2[:fields].fetch(:callee)).to eql(k_method5.fetch(:id))
        expect(k_call2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(k_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(k_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(k_call2, :receiver).size).to eq(1)

        expect(constant_read_node7[:kind]).to eq(:constant_read)
        expect(constant_read_node7[:line]).to eql(26)
        expect(constant_read_node7[:fields].compact.size).to eq(4)
        expect(constant_read_node7[:fields].fetch(:name)).to eq(:C)
        expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node7[:fields].fetch(:type)).to eq(:"#<Class:C>")
        expect(constant_read_node7[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node7)).to be_empty
        expect(k_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(k_call2, :arguments).size).to eq(1)

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(26)
        expect(argument_node7[:fields].compact.size).to eq(1)
        expect(argument_node7[:fields].fetch(:parameter)).to eql(a_definition5.fetch(:id))
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(26)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node6)).to be_empty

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

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(27)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:j)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(j_method2.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(constant_read_node8[:kind]).to eq(:constant_read)
        expect(constant_read_node8[:line]).to eql(27)
        expect(constant_read_node8[:fields].compact.size).to eq(4)
        expect(constant_read_node8[:fields].fetch(:name)).to eq(:D)
        expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node8[:fields].fetch(:type)).to eq(:"#<Class:D>")
        expect(constant_read_node8[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node8)).to be_empty

        expect(write_w[:kind]).to eq(:write)
        expect(write_w[:line]).to eql(28)
        expect(write_w[:fields].compact).to be_empty
        expect(populated_blocks(write_w).keys).to contain_exactly(:target, :value)
        expect(write_w[:blocks][:target][:reachable]).to be_nil
        expect(children(write_w, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(28)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(w_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_w, :value).size).to eq(1)

        expect(call_node3[:kind]).to eq(:call)
        expect(call_node3[:line]).to eql(28)
        expect(call_node3[:fields].compact.size).to eq(6)
        expect(call_node3[:fields].fetch(:name)).to eq(:t)
        expect(call_node3[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node3[:fields].fetch(:forwarding)).to be(false)
        expect(call_node3[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node3[:fields].fetch(:callee)).to eql(t_method2.fetch(:id))
        expect(call_node3[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(call_node3).keys).to contain_exactly(:receiver)
        expect(call_node3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node3, :receiver).size).to eq(1)

        expect(constant_read_node9[:kind]).to eq(:constant_read)
        expect(constant_read_node9[:line]).to eql(28)
        expect(constant_read_node9[:fields].compact.size).to eq(4)
        expect(constant_read_node9[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node9[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node9[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(constant_read_node9[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node9)).to be_empty
      end
    end

    context "with super without arguments and with arguments whose method does not take their number" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.k(a, b = 1) = b
        end
        class B < A
          def self.k(a, b, c) = super
        end
        class E < A
          def self.k = super(1, 2, 3)
        end
        u = B.k(1, 2, 3)
        v = E.k
      RUBY

      let(:a_class) { statements.fetch(2) }
      let(:a_class_scope) { children(a_class, :body).fetch(0) }
      let(:k_method) { children(a_class_scope, :body).fetch(0) }
      let(:k_method_scope) { children(k_method, :body).fetch(0) }
      let(:return_value) { children(k_method_scope, :variables).fetch(3) }
      let(:self_definition2) { children(a_class_scope, :variables).fetch(0) }
      let(:a_definition) { children(k_method_scope, :variables).fetch(1) }
      let(:b_definition) { children(k_method_scope, :variables).fetch(2) }
      let(:b_class) { statements.fetch(3) }
      let(:b_class_scope) { children(b_class, :body).fetch(0) }
      let(:k_method2) { children(b_class_scope, :body).fetch(0) }
      let(:k_method2_scope) { children(k_method2, :body).fetch(0) }
      let(:return_value2) { children(k_method2_scope, :variables).fetch(4) }
      let(:self_definition3) { children(b_class_scope, :variables).fetch(0) }
      let(:a_definition2) { children(k_method2_scope, :variables).fetch(1) }
      let(:b_definition2) { children(k_method2_scope, :variables).fetch(2) }
      let(:c_definition) { children(k_method2_scope, :variables).fetch(3) }
      let(:return_value3) { children(k_method2_scope, :variables).fetch(5) }
      let(:e_class) { statements.fetch(4) }
      let(:e_class_scope) { children(e_class, :body).fetch(0) }
      let(:k_method3) { children(e_class_scope, :body).fetch(0) }
      let(:k_method3_scope) { children(k_method3, :body).fetch(0) }
      let(:return_value4) { children(k_method3_scope, :variables).fetch(1) }
      let(:self_definition4) { children(e_class_scope, :variables).fetch(0) }
      let(:return_value5) { children(k_method3_scope, :variables).fetch(2) }
      let(:u_definition) { variable_definitions.fetch(1) }
      let(:v_definition) { variable_definitions.fetch(2) }
      let(:write_u) { statements.fetch(5) }
      let(:k_call) { children(write_u, :value).fetch(0) }
      let(:write_v) { statements.fetch(6) }
      let(:constant_read_node) { children(a_class, :constant_path).fetch(0) }
      let(:local_variable_read_node) { children(k_method, :receiver).fetch(0) }
      let(:parameter_node) { children(k_method, :positional_parameters).fetch(0) }
      let(:parameter_node2) { children(k_method, :positional_parameters).fetch(1) }
      let(:integer_node) { children(parameter_node2, :value).fetch(0) }
      let(:variable_definition_node) { children(k_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(k_method_scope, :body).fetch(0) }
      let(:constant_read_node2) { children(b_class, :constant_path).fetch(0) }
      let(:k_method2_block_names) { %i[receiver positional_parameters block_parameter body] }
      let(:local_variable_read_node3) { children(k_method2, :receiver).fetch(0) }
      let(:parameter_node3) { children(k_method2, :positional_parameters).fetch(0) }
      let(:parameter_node4) { children(k_method2, :positional_parameters).fetch(1) }
      let(:parameter_node5) { children(k_method2, :positional_parameters).fetch(2) }
      let(:parameter_node6) { children(k_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node2) { children(k_method2_scope, :variables).fetch(0) }
      let(:super_node) { children(k_method2_scope, :body).fetch(0) }
      let(:argument_node) { children(super_node, :arguments).fetch(0) }
      let(:local_variable_read_node4) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(super_node, :arguments).fetch(1) }
      let(:local_variable_read_node5) { children(argument_node2, :value).fetch(0) }
      let(:argument_node3) { children(super_node, :arguments).fetch(2) }
      let(:local_variable_read_node6) { children(argument_node3, :value).fetch(0) }
      let(:constant_read_node3) { children(e_class, :constant_path).fetch(0) }
      let(:local_variable_read_node7) { children(k_method3, :receiver).fetch(0) }
      let(:parameter_node7) { children(k_method3, :block_parameter).fetch(0) }
      let(:variable_definition_node3) { children(k_method3_scope, :variables).fetch(0) }
      let(:super_node2) { children(k_method3_scope, :body).fetch(0) }
      let(:argument_node4) { children(super_node2, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node4, :value).fetch(0) }
      let(:argument_node5) { children(super_node2, :arguments).fetch(1) }
      let(:integer_node3) { children(argument_node5, :value).fetch(0) }
      let(:argument_node6) { children(super_node2, :arguments).fetch(2) }
      let(:integer_node4) { children(argument_node6, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_u, :target).fetch(0) }
      let(:constant_read_node4) { children(k_call, :receiver).fetch(0) }
      let(:argument_node7) { children(k_call, :arguments).fetch(0) }
      let(:integer_node5) { children(argument_node7, :value).fetch(0) }
      let(:argument_node8) { children(k_call, :arguments).fetch(1) }
      let(:integer_node6) { children(argument_node8, :value).fetch(0) }
      let(:argument_node9) { children(k_call, :arguments).fetch(2) }
      let(:integer_node7) { children(argument_node9, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_v, :target).fetch(0) }
      let(:call_node) { children(write_v, :value).fetch(0) }
      let(:constant_read_node5) { children(call_node, :receiver).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(3)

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
        expect(u_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(u_definition)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(v_definition)).to be_empty
        expect(statements.drop(2).size).to eq(5)

        expect(a_class[:kind]).to eq(:class)
        expect(a_class[:line]).to eql(5)
        expect(a_class[:fields].compact.size).to eq(1)
        expect(a_class[:fields].fetch(:ancestors)).to eq(%i[A Object BasicObject])
        expect(populated_blocks(a_class).keys).to contain_exactly(:constant_path, :body)
        expect(a_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(a_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(a_class, :body).size).to eq(1)

        expect(a_class_scope[:kind]).to eq(:scope)
        expect(a_class_scope[:line]).to eql(5)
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
        expect(children(a_class_scope, :body).size).to eq(1)

        expect(k_method[:kind]).to eq(:method_definition)
        expect(k_method[:line]).to eql(6)
        expect(k_method[:fields].compact.size).to eq(4)
        expect(k_method[:fields].fetch(:name)).to eq(:k)
        expect(k_method[:fields].fetch(:kind)).to eq(:def)
        expect(k_method[:fields].fetch(:forwarding)).to be(false)
        expect(k_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(k_method).keys).to contain_exactly(:receiver, :positional_parameters, :body)
        expect(k_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(k_method, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(k_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(k_method, :positional_parameters).size).to eq(2)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(6)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(parameter_node2).keys).to contain_exactly(:value)
        expect(parameter_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node2, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(children(k_method, :body).size).to eq(1)

        expect(k_method_scope[:kind]).to eq(:scope)
        expect(k_method_scope[:line]).to eql(6)
        expect(k_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(k_method_scope).keys).to contain_exactly(:variables, :body)
        expect(k_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(k_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(1)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(1)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(populated_blocks(b_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(k_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(k_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(6)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(b_class[:kind]).to eq(:class)
        expect(b_class[:line]).to eql(8)
        expect(b_class[:fields].compact.size).to eq(1)
        expect(b_class[:fields].fetch(:ancestors)).to eq(%i[B A Object BasicObject])
        expect(populated_blocks(b_class).keys).to contain_exactly(:constant_path, :body)
        expect(b_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(b_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(8)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(b_class, :body).size).to eq(1)

        expect(b_class_scope[:kind]).to eq(:scope)
        expect(b_class_scope[:line]).to eql(8)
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
        expect(children(b_class_scope, :body).size).to eq(1)

        expect(k_method2[:kind]).to eq(:method_definition)
        expect(k_method2[:line]).to eql(9)
        expect(k_method2[:fields].compact.size).to eq(4)
        expect(k_method2[:fields].fetch(:name)).to eq(:k)
        expect(k_method2[:fields].fetch(:kind)).to eq(:def)
        expect(k_method2[:fields].fetch(:forwarding)).to be(false)
        expect(k_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(k_method2).keys).to contain_exactly(*k_method2_block_names)
        expect(k_method2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(k_method2, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(9)
        expect(local_variable_read_node3[:fields].compact.size).to eq(1)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(k_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(k_method2, :positional_parameters).size).to eq(3)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(9)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(9)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(b_definition2.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(9)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(k_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(k_method2, :block_parameter).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to be_nil
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(children(k_method2, :body).size).to eq(1)

        expect(k_method2_scope[:kind]).to eq(:scope)
        expect(k_method2_scope[:line]).to eql(9)
        expect(k_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(k_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(k_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(k_method2_scope, :variables).size).to eq(6)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(a_definition2[:kind]).to eq(:variable_definition)
        expect(a_definition2[:line]).to be_nil
        expect(a_definition2[:fields].compact.size).to eq(2)
        expect(a_definition2[:fields].fetch(:name)).to eq(:a)
        expect(a_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition2)).to be_empty

        expect(b_definition2[:kind]).to eq(:variable_definition)
        expect(b_definition2[:line]).to be_nil
        expect(b_definition2[:fields].compact.size).to eq(2)
        expect(b_definition2[:fields].fetch(:name)).to eq(:b)
        expect(b_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(b_definition2)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(c_definition)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value3)).to be_empty
        expect(children(k_method2_scope, :body).size).to eq(1)

        expect(super_node[:kind]).to eq(:super)
        expect(super_node[:line]).to eql(9)
        expect(super_node[:fields].compact.size).to eq(3)
        expect(super_node[:fields].fetch(:forwarding)).to be(false)
        expect(super_node[:fields].fetch(:callee)).to eql(k_method.fetch(:id))
        expect(super_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(super_node).keys).to contain_exactly(:arguments)
        expect(super_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(super_node, :arguments).size).to eq(3)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(9)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(9)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(a_definition2.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(9)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(9)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(b_definition2.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node5)).to be_empty

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(9)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(9)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node6)).to be_empty

        expect(e_class[:kind]).to eq(:class)
        expect(e_class[:line]).to eql(11)
        expect(e_class[:fields].compact.size).to eq(1)
        expect(e_class[:fields].fetch(:ancestors)).to eq(%i[E A Object BasicObject])
        expect(populated_blocks(e_class).keys).to contain_exactly(:constant_path, :body)
        expect(e_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(e_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(11)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:E)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(children(e_class, :body).size).to eq(1)

        expect(e_class_scope[:kind]).to eq(:scope)
        expect(e_class_scope[:line]).to eql(11)
        expect(e_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(e_class_scope).keys).to contain_exactly(:variables, :body)
        expect(e_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(e_class_scope, :variables).size).to eq(1)

        expect(self_definition4[:kind]).to eq(:variable_definition)
        expect(self_definition4[:line]).to be_nil
        expect(self_definition4[:fields].compact.size).to eq(2)
        expect(self_definition4[:fields].fetch(:name)).to eq(:self)
        expect(self_definition4[:fields].fetch(:type)).to eq(:"#<Class:E>")
        expect(populated_blocks(self_definition4)).to be_empty
        expect(children(e_class_scope, :body).size).to eq(1)

        expect(k_method3[:kind]).to eq(:method_definition)
        expect(k_method3[:line]).to eql(12)
        expect(k_method3[:fields].compact.size).to eq(4)
        expect(k_method3[:fields].fetch(:name)).to eq(:k)
        expect(k_method3[:fields].fetch(:kind)).to eq(:def)
        expect(k_method3[:fields].fetch(:forwarding)).to be(false)
        expect(k_method3[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(k_method3).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(k_method3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(k_method3, :receiver).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(12)
        expect(local_variable_read_node7[:fields].compact.size).to eq(1)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(self_definition4.fetch(:id))
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(k_method3[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(k_method3, :block_parameter).size).to eq(1)

        expect(parameter_node7[:kind]).to eq(:parameter)
        expect(parameter_node7[:line]).to be_nil
        expect(parameter_node7[:fields].compact.size).to eq(1)
        expect(parameter_node7[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(parameter_node7)).to be_empty
        expect(children(k_method3, :body).size).to eq(1)

        expect(k_method3_scope[:kind]).to eq(:scope)
        expect(k_method3_scope[:line]).to eql(12)
        expect(k_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(k_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(k_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(k_method3_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:E>")
        expect(populated_blocks(variable_definition_node3)).to be_empty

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
        expect(children(k_method3_scope, :body).size).to eq(1)

        expect(super_node2[:kind]).to eq(:super)
        expect(super_node2[:line]).to eql(12)
        expect(super_node2[:fields].compact.size).to eq(3)
        expect(super_node2[:fields].fetch(:forwarding)).to be(false)
        expect(super_node2[:fields].fetch(:callee)).to eql(k_method.fetch(:id))
        expect(super_node2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(super_node2).keys).to contain_exactly(:arguments)
        expect(super_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(super_node2, :arguments).size).to eq(3)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(12)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(12)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(12)
        expect(argument_node5[:fields].compact).to be_empty
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(12)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(12)
        expect(argument_node6[:fields].compact).to be_empty
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(12)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(write_u[:kind]).to eq(:write)
        expect(write_u[:line]).to eql(14)
        expect(write_u[:fields].compact).to be_empty
        expect(populated_blocks(write_u).keys).to contain_exactly(:target, :value)
        expect(write_u[:blocks][:target][:reachable]).to be_nil
        expect(children(write_u, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(14)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_u, :value).size).to eq(1)

        expect(k_call[:kind]).to eq(:call)
        expect(k_call[:line]).to eql(14)
        expect(k_call[:fields].compact.size).to eq(6)
        expect(k_call[:fields].fetch(:name)).to eq(:k)
        expect(k_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(k_call[:fields].fetch(:forwarding)).to be(false)
        expect(k_call[:fields].fetch(:attribute_write)).to be(false)
        expect(k_call[:fields].fetch(:callee)).to eql(k_method2.fetch(:id))
        expect(k_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(k_call).keys).to contain_exactly(:receiver, :arguments)
        expect(k_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(k_call, :receiver).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(14)
        expect(constant_read_node4[:fields].compact.size).to eq(4)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node4[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(constant_read_node4[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(children(k_call, :arguments).size).to eq(3)

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(14)
        expect(argument_node7[:fields].compact.size).to eq(1)
        expect(argument_node7[:fields].fetch(:parameter)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(14)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(argument_node8[:kind]).to eq(:argument)
        expect(argument_node8[:line]).to eql(14)
        expect(argument_node8[:fields].compact.size).to eq(1)
        expect(argument_node8[:fields].fetch(:parameter)).to eql(b_definition2.fetch(:id))
        expect(populated_blocks(argument_node8).keys).to contain_exactly(:value)
        expect(argument_node8[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node8, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(14)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node6)).to be_empty

        expect(argument_node9[:kind]).to eq(:argument)
        expect(argument_node9[:line]).to eql(14)
        expect(argument_node9[:fields].compact.size).to eq(1)
        expect(argument_node9[:fields].fetch(:parameter)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(argument_node9).keys).to contain_exactly(:value)
        expect(argument_node9[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node9, :value).size).to eq(1)

        expect(integer_node7[:kind]).to eq(:integer)
        expect(integer_node7[:line]).to eql(14)
        expect(integer_node7[:fields].compact.size).to eq(1)
        expect(integer_node7[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node7)).to be_empty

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

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(15)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:k)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(k_method3.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(15)
        expect(constant_read_node5[:fields].compact.size).to eq(4)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:E)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node5[:fields].fetch(:type)).to eq(:"#<Class:E>")
        expect(constant_read_node5[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node5)).to be_empty
      end
    end

    context "with super outside a method and super whose ancestors define no method or remove it with undef_method" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.j = 1
        end
        class E
          def self.q = super
        end
        class F < A
          class << self
            undef_method :j
          end
        end
        class G < F
          def self.j = super
        end
        q = E.q
        r = G.j
        s = super(1)
      RUBY

      let(:a_class) { statements.fetch(2) }
      let(:a_class_scope) { children(a_class, :body).fetch(0) }
      let(:j_method) { children(a_class_scope, :body).fetch(0) }
      let(:j_method_scope) { children(j_method, :body).fetch(0) }
      let(:return_value) { children(j_method_scope, :variables).fetch(1) }
      let(:self_definition2) { children(a_class_scope, :variables).fetch(0) }
      let(:e_class) { statements.fetch(3) }
      let(:e_class_scope) { children(e_class, :body).fetch(0) }
      let(:q_method) { children(e_class_scope, :body).fetch(0) }
      let(:q_method_scope) { children(q_method, :body).fetch(0) }
      let(:return_value2) { children(q_method_scope, :variables).fetch(1) }
      let(:self_definition3) { children(e_class_scope, :variables).fetch(0) }
      let(:return_value3) { children(q_method_scope, :variables).fetch(2) }
      let(:f_class) { statements.fetch(4) }
      let(:f_class_scope) { children(f_class, :body).fetch(0) }
      let(:self_definition4) { children(f_class_scope, :variables).fetch(0) }
      let(:g_class) { statements.fetch(5) }
      let(:g_class_scope) { children(g_class, :body).fetch(0) }
      let(:j_method2) { children(g_class_scope, :body).fetch(0) }
      let(:j_method2_scope) { children(j_method2, :body).fetch(0) }
      let(:return_value4) { children(j_method2_scope, :variables).fetch(1) }
      let(:self_definition5) { children(g_class_scope, :variables).fetch(0) }
      let(:return_value5) { children(j_method2_scope, :variables).fetch(2) }
      let(:q_definition) { variable_definitions.fetch(1) }
      let(:r_definition) { variable_definitions.fetch(2) }
      let(:s_definition) { variable_definitions.fetch(3) }
      let(:write_q) { statements.fetch(6) }
      let(:write_r) { statements.fetch(7) }
      let(:write_s) { statements.fetch(8) }
      let(:constant_read_node) { children(a_class, :constant_path).fetch(0) }
      let(:local_variable_read_node) { children(j_method, :receiver).fetch(0) }
      let(:variable_definition_node) { children(j_method_scope, :variables).fetch(0) }
      let(:integer_node) { children(j_method_scope, :body).fetch(0) }
      let(:constant_read_node2) { children(e_class, :constant_path).fetch(0) }
      let(:local_variable_read_node2) { children(q_method, :receiver).fetch(0) }
      let(:parameter_node) { children(q_method, :block_parameter).fetch(0) }
      let(:variable_definition_node2) { children(q_method_scope, :variables).fetch(0) }
      let(:super_node) { children(q_method_scope, :body).fetch(0) }
      let(:constant_read_node3) { children(f_class, :constant_path).fetch(0) }
      let(:singleton_class_node) { children(f_class_scope, :body).fetch(0) }
      let(:local_variable_read_node3) { children(singleton_class_node, :expression).fetch(0) }
      let(:scope_node) { children(singleton_class_node, :body).fetch(0) }
      let(:variable_definition_node3) { children(scope_node, :variables).fetch(0) }
      let(:method_definition_node) { children(scope_node, :body).fetch(0) }
      let(:constant_read_node4) { children(g_class, :constant_path).fetch(0) }
      let(:local_variable_read_node4) { children(j_method2, :receiver).fetch(0) }
      let(:parameter_node2) { children(j_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node4) { children(j_method2_scope, :variables).fetch(0) }
      let(:super_node2) { children(j_method2_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_q, :target).fetch(0) }
      let(:call_node) { children(write_q, :value).fetch(0) }
      let(:constant_read_node5) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_target_node2) { children(write_r, :target).fetch(0) }
      let(:call_node2) { children(write_r, :value).fetch(0) }
      let(:constant_read_node6) { children(call_node2, :receiver).fetch(0) }
      let(:local_variable_target_node3) { children(write_s, :target).fetch(0) }
      let(:super_node3) { children(write_s, :value).fetch(0) }
      let(:argument_node) { children(super_node3, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(4)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(q_definition[:kind]).to eq(:variable_definition)
        expect(q_definition[:line]).to be_nil
        expect(q_definition[:fields].compact.size).to eq(1)
        expect(q_definition[:fields].fetch(:name)).to eq(:q)
        expect(populated_blocks(q_definition)).to be_empty

        expect(r_definition[:kind]).to eq(:variable_definition)
        expect(r_definition[:line]).to be_nil
        expect(r_definition[:fields].compact.size).to eq(1)
        expect(r_definition[:fields].fetch(:name)).to eq(:r)
        expect(populated_blocks(r_definition)).to be_empty

        expect(s_definition[:kind]).to eq(:variable_definition)
        expect(s_definition[:line]).to be_nil
        expect(s_definition[:fields].compact.size).to eq(1)
        expect(s_definition[:fields].fetch(:name)).to eq(:s)
        expect(populated_blocks(s_definition)).to be_empty
        expect(statements.drop(2).size).to eq(7)

        expect(a_class[:kind]).to eq(:class)
        expect(a_class[:line]).to eql(5)
        expect(a_class[:fields].compact.size).to eq(1)
        expect(a_class[:fields].fetch(:ancestors)).to eq(%i[A Object BasicObject])
        expect(populated_blocks(a_class).keys).to contain_exactly(:constant_path, :body)
        expect(a_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(a_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(a_class, :body).size).to eq(1)

        expect(a_class_scope[:kind]).to eq(:scope)
        expect(a_class_scope[:line]).to eql(5)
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
        expect(children(a_class_scope, :body).size).to eq(1)

        expect(j_method[:kind]).to eq(:method_definition)
        expect(j_method[:line]).to eql(6)
        expect(j_method[:fields].compact.size).to eq(4)
        expect(j_method[:fields].fetch(:name)).to eq(:j)
        expect(j_method[:fields].fetch(:kind)).to eq(:def)
        expect(j_method[:fields].fetch(:forwarding)).to be(false)
        expect(j_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(j_method).keys).to contain_exactly(:receiver, :body)
        expect(j_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(j_method, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(j_method[:blocks][:body][:reachable]).to be_nil
        expect(children(j_method, :body).size).to eq(1)

        expect(j_method_scope[:kind]).to eq(:scope)
        expect(j_method_scope[:line]).to eql(6)
        expect(j_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(j_method_scope).keys).to contain_exactly(:variables, :body)
        expect(j_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(j_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(j_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(j_method_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(e_class[:kind]).to eq(:class)
        expect(e_class[:line]).to eql(8)
        expect(e_class[:fields].compact.size).to eq(1)
        expect(e_class[:fields].fetch(:ancestors)).to eq(%i[E Object BasicObject])
        expect(populated_blocks(e_class).keys).to contain_exactly(:constant_path, :body)
        expect(e_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(e_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(8)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:E)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(e_class, :body).size).to eq(1)

        expect(e_class_scope[:kind]).to eq(:scope)
        expect(e_class_scope[:line]).to eql(8)
        expect(e_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(e_class_scope).keys).to contain_exactly(:variables, :body)
        expect(e_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(e_class_scope, :variables).size).to eq(1)

        expect(self_definition3[:kind]).to eq(:variable_definition)
        expect(self_definition3[:line]).to be_nil
        expect(self_definition3[:fields].compact.size).to eq(2)
        expect(self_definition3[:fields].fetch(:name)).to eq(:self)
        expect(self_definition3[:fields].fetch(:type)).to eq(:"#<Class:E>")
        expect(populated_blocks(self_definition3)).to be_empty
        expect(children(e_class_scope, :body).size).to eq(1)

        expect(q_method[:kind]).to eq(:method_definition)
        expect(q_method[:line]).to eql(9)
        expect(q_method[:fields].compact.size).to eq(4)
        expect(q_method[:fields].fetch(:name)).to eq(:q)
        expect(q_method[:fields].fetch(:kind)).to eq(:def)
        expect(q_method[:fields].fetch(:forwarding)).to be(false)
        expect(q_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(q_method).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(q_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(q_method, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(9)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(q_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(q_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(q_method[:blocks][:body][:reachable]).to be_nil
        expect(children(q_method, :body).size).to eq(1)

        expect(q_method_scope[:kind]).to eq(:scope)
        expect(q_method_scope[:line]).to eql(9)
        expect(q_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(q_method_scope).keys).to contain_exactly(:variables, :body)
        expect(q_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(q_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:E>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact).to be_empty
        expect(populated_blocks(return_value2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value3)).to be_empty
        expect(q_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(q_method_scope, :body).size).to eq(1)

        expect(super_node[:kind]).to eq(:super)
        expect(super_node[:line]).to eql(9)
        expect(super_node[:fields].compact.size).to eq(1)
        expect(super_node[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(super_node)).to be_empty

        expect(f_class[:kind]).to eq(:class)
        expect(f_class[:line]).to eql(11)
        expect(f_class[:fields].compact.size).to eq(1)
        expect(f_class[:fields].fetch(:ancestors)).to eq(%i[F A Object BasicObject])
        expect(populated_blocks(f_class).keys).to contain_exactly(:constant_path, :body)
        expect(f_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(f_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(11)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:F)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(children(f_class, :body).size).to eq(1)

        expect(f_class_scope[:kind]).to eq(:scope)
        expect(f_class_scope[:line]).to eql(11)
        expect(f_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_class_scope).keys).to contain_exactly(:variables, :body)
        expect(f_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_class_scope, :variables).size).to eq(1)

        expect(self_definition4[:kind]).to eq(:variable_definition)
        expect(self_definition4[:line]).to be_nil
        expect(self_definition4[:fields].compact.size).to eq(2)
        expect(self_definition4[:fields].fetch(:name)).to eq(:self)
        expect(self_definition4[:fields].fetch(:type)).to eq(:"#<Class:F>")
        expect(populated_blocks(self_definition4)).to be_empty
        expect(children(f_class_scope, :body).size).to eq(1)

        expect(singleton_class_node[:kind]).to eq(:singleton_class)
        expect(singleton_class_node[:line]).to eql(12)
        expect(singleton_class_node[:fields].compact).to be_empty
        expect(populated_blocks(singleton_class_node).keys).to contain_exactly(:expression, :body)
        expect(singleton_class_node[:blocks][:expression][:reachable]).to be_nil
        expect(children(singleton_class_node, :expression).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(12)
        expect(local_variable_read_node3[:fields].compact.size).to eq(1)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(self_definition4.fetch(:id))
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(singleton_class_node[:blocks][:body][:reachable]).to be_nil
        expect(children(singleton_class_node, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(12)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables, :body)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:#<Class:F>>")
        expect(populated_blocks(variable_definition_node3)).to be_empty
        expect(scope_node[:blocks][:body][:reachable]).to be_nil
        expect(children(scope_node, :body).size).to eq(1)

        expect(method_definition_node[:kind]).to eq(:method_definition)
        expect(method_definition_node[:line]).to eql(13)
        expect(method_definition_node[:fields].compact.size).to eq(3)
        expect(method_definition_node[:fields].fetch(:name)).to eq(:j)
        expect(method_definition_node[:fields].fetch(:kind)).to eq(:undef_method)
        expect(method_definition_node[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(method_definition_node)).to be_empty

        expect(g_class[:kind]).to eq(:class)
        expect(g_class[:line]).to eql(16)
        expect(g_class[:fields].compact.size).to eq(1)
        expect(g_class[:fields].fetch(:ancestors)).to eq(%i[G F A Object BasicObject])
        expect(populated_blocks(g_class).keys).to contain_exactly(:constant_path, :body)
        expect(g_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(g_class, :constant_path).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(16)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:G)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(children(g_class, :body).size).to eq(1)

        expect(g_class_scope[:kind]).to eq(:scope)
        expect(g_class_scope[:line]).to eql(16)
        expect(g_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(g_class_scope).keys).to contain_exactly(:variables, :body)
        expect(g_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(g_class_scope, :variables).size).to eq(1)

        expect(self_definition5[:kind]).to eq(:variable_definition)
        expect(self_definition5[:line]).to be_nil
        expect(self_definition5[:fields].compact.size).to eq(2)
        expect(self_definition5[:fields].fetch(:name)).to eq(:self)
        expect(self_definition5[:fields].fetch(:type)).to eq(:"#<Class:G>")
        expect(populated_blocks(self_definition5)).to be_empty
        expect(children(g_class_scope, :body).size).to eq(1)

        expect(j_method2[:kind]).to eq(:method_definition)
        expect(j_method2[:line]).to eql(17)
        expect(j_method2[:fields].compact.size).to eq(4)
        expect(j_method2[:fields].fetch(:name)).to eq(:j)
        expect(j_method2[:fields].fetch(:kind)).to eq(:def)
        expect(j_method2[:fields].fetch(:forwarding)).to be(false)
        expect(j_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(j_method2).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(j_method2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(j_method2, :receiver).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(17)
        expect(local_variable_read_node4[:fields].compact.size).to eq(1)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(self_definition5.fetch(:id))
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(j_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(j_method2, :block_parameter).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to be_nil
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(j_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(j_method2, :body).size).to eq(1)

        expect(j_method2_scope[:kind]).to eq(:scope)
        expect(j_method2_scope[:line]).to eql(17)
        expect(j_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(j_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(j_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(j_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:G>")
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact).to be_empty
        expect(populated_blocks(return_value4)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value5)).to be_empty
        expect(j_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(j_method2_scope, :body).size).to eq(1)

        expect(super_node2[:kind]).to eq(:super)
        expect(super_node2[:line]).to eql(17)
        expect(super_node2[:fields].compact.size).to eq(1)
        expect(super_node2[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(super_node2)).to be_empty

        expect(write_q[:kind]).to eq(:write)
        expect(write_q[:line]).to eql(19)
        expect(write_q[:fields].compact).to be_empty
        expect(populated_blocks(write_q).keys).to contain_exactly(:target, :value)
        expect(write_q[:blocks][:target][:reachable]).to be_nil
        expect(children(write_q, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(19)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(q_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_q, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(19)
        expect(call_node[:fields].compact.size).to eq(5)
        expect(call_node[:fields].fetch(:name)).to eq(:q)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(q_method.fetch(:id))
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(19)
        expect(constant_read_node5[:fields].compact.size).to eq(4)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:E)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node5[:fields].fetch(:type)).to eq(:"#<Class:E>")
        expect(constant_read_node5[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node5)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(20)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(20)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_r, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(20)
        expect(call_node2[:fields].compact.size).to eq(5)
        expect(call_node2[:fields].fetch(:name)).to eq(:j)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(j_method2.fetch(:id))
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(20)
        expect(constant_read_node6[:fields].compact.size).to eq(4)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:G)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node6[:fields].fetch(:type)).to eq(:"#<Class:G>")
        expect(constant_read_node6[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node6)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(21)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(21)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_s[:blocks][:value][:reachable]).to be_nil
        expect(children(write_s, :value).size).to eq(1)

        expect(super_node3[:kind]).to eq(:super)
        expect(super_node3[:line]).to eql(21)
        expect(super_node3[:fields].compact.size).to eq(1)
        expect(super_node3[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(super_node3).keys).to contain_exactly(:arguments)
        expect(super_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(super_node3, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(21)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(21)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with super without arguments and super with ... in methods that forward their arguments with ..." do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.f(a, k: 1) = k
        end
        class B < A
          def self.f(...) = super
        end
        class C < A
          def self.f(...) = super(...)
        end
        f = B.f(1, k: 2.5)
        g = C.f(1)
      RUBY

      let(:a_class) { statements.fetch(2) }
      let(:a_class_scope) { children(a_class, :body).fetch(0) }
      let(:f_method) { children(a_class_scope, :body).fetch(0) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:return_value) { children(f_method_scope, :variables).fetch(3) }
      let(:self_definition2) { children(a_class_scope, :variables).fetch(0) }
      let(:a_definition) { children(f_method_scope, :variables).fetch(1) }
      let(:k_definition) { children(f_method_scope, :variables).fetch(2) }
      let(:f_method2) { children(a_class_scope, :body).fetch(1) }
      let(:f_method2_scope) { children(f_method2, :body).fetch(0) }
      let(:return_value2) { children(f_method2_scope, :variables).fetch(3) }
      let(:a_definition2) { children(f_method2_scope, :variables).fetch(1) }
      let(:k_definition2) { children(f_method2_scope, :variables).fetch(2) }
      let(:b_class) { statements.fetch(3) }
      let(:b_class_scope) { children(b_class, :body).fetch(0) }
      let(:f_method3) { children(b_class_scope, :body).fetch(0) }
      let(:f_method3_scope) { children(f_method3, :body).fetch(0) }
      let(:return_value3) { children(f_method3_scope, :variables).fetch(1) }
      let(:self_definition3) { children(b_class_scope, :variables).fetch(0) }
      let(:return_value4) { children(f_method3_scope, :variables).fetch(3) }
      let(:k_definition3) { children(f_method3_scope, :variables).fetch(4) }
      let(:return_value5) { children(f_method3_scope, :variables).fetch(2) }
      let(:c_class) { statements.fetch(4) }
      let(:c_class_scope) { children(c_class, :body).fetch(0) }
      let(:f_method4) { children(c_class_scope, :body).fetch(0) }
      let(:f_method4_scope) { children(f_method4, :body).fetch(0) }
      let(:return_value6) { children(f_method4_scope, :variables).fetch(1) }
      let(:self_definition4) { children(c_class_scope, :variables).fetch(0) }
      let(:return_value7) { children(f_method4_scope, :variables).fetch(3) }
      let(:return_value8) { children(f_method4_scope, :variables).fetch(2) }
      let(:f_definition) { variable_definitions.fetch(1) }
      let(:g_definition) { variable_definitions.fetch(2) }
      let(:super_node) { children(f_method3_scope, :body).fetch(0) }
      let(:write_f) { statements.fetch(5) }
      let(:f_call) { children(write_f, :value).fetch(0) }
      let(:write_g) { statements.fetch(6) }
      let(:f_call2) { children(write_g, :value).fetch(0) }
      let(:constant_read_node) { children(a_class, :constant_path).fetch(0) }
      let(:f_method_block_names) { %i[receiver positional_parameters keyword_parameters body] }
      let(:local_variable_read_node) { children(f_method, :receiver).fetch(0) }
      let(:parameter_node) { children(f_method, :positional_parameters).fetch(0) }
      let(:parameter_node2) { children(f_method, :keyword_parameters).fetch(0) }
      let(:integer_node) { children(parameter_node2, :value).fetch(0) }
      let(:variable_definition_node) { children(f_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(f_method_scope, :body).fetch(0) }
      let(:local_variable_read_node3) { children(f_method2, :receiver).fetch(0) }
      let(:parameter_node3) { children(f_method2, :positional_parameters).fetch(0) }
      let(:parameter_node4) { children(f_method2, :keyword_parameters).fetch(0) }
      let(:integer_node2) { children(parameter_node4, :value).fetch(0) }
      let(:variable_definition_node2) { children(f_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node4) { children(f_method2_scope, :body).fetch(0) }
      let(:constant_read_node2) { children(b_class, :constant_path).fetch(0) }
      let(:f_method3_block_names) { %i[receiver positional_parameters keyword_parameters block_parameter body] }
      let(:local_variable_read_node5) { children(f_method3, :receiver).fetch(0) }
      let(:parameter_node5) { children(f_method3, :positional_parameters).fetch(0) }
      let(:parameter_node6) { children(f_method3, :keyword_parameters).fetch(0) }
      let(:parameter_node7) { children(f_method3, :block_parameter).fetch(0) }
      let(:variable_definition_node3) { children(f_method3_scope, :variables).fetch(0) }
      let(:argument_node) { children(super_node, :arguments).fetch(0) }
      let(:local_variable_read_node6) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(super_node, :arguments).fetch(1) }
      let(:local_variable_read_node7) { children(argument_node2, :value).fetch(0) }
      let(:constant_read_node3) { children(c_class, :constant_path).fetch(0) }
      let(:f_method4_block_names) { %i[receiver positional_parameters block_parameter body] }
      let(:local_variable_read_node8) { children(f_method4, :receiver).fetch(0) }
      let(:parameter_node8) { children(f_method4, :positional_parameters).fetch(0) }
      let(:parameter_node9) { children(f_method4, :block_parameter).fetch(0) }
      let(:variable_definition_node4) { children(f_method4_scope, :variables).fetch(0) }
      let(:super_node2) { children(f_method4_scope, :body).fetch(0) }
      let(:argument_node3) { children(super_node2, :arguments).fetch(0) }
      let(:local_variable_read_node9) { children(argument_node3, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_f, :target).fetch(0) }
      let(:constant_read_node4) { children(f_call, :receiver).fetch(0) }
      let(:argument_node4) { children(f_call, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node4, :value).fetch(0) }
      let(:argument_node5) { children(f_call, :arguments).fetch(1) }
      let(:float_node) { children(argument_node5, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_g, :target).fetch(0) }
      let(:constant_read_node5) { children(f_call2, :receiver).fetch(0) }
      let(:argument_node6) { children(f_call2, :arguments).fetch(0) }
      let(:integer_node4) { children(argument_node6, :value).fetch(0) }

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
        expect(f_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(f_definition)).to be_empty

        expect(g_definition[:kind]).to eq(:variable_definition)
        expect(g_definition[:line]).to be_nil
        expect(g_definition[:fields].compact.size).to eq(2)
        expect(g_definition[:fields].fetch(:name)).to eq(:g)
        expect(g_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(g_definition)).to be_empty
        expect(statements.drop(2).size).to eq(5)

        expect(a_class[:kind]).to eq(:class)
        expect(a_class[:line]).to eql(5)
        expect(a_class[:fields].compact.size).to eq(1)
        expect(a_class[:fields].fetch(:ancestors)).to eq(%i[A Object BasicObject])
        expect(populated_blocks(a_class).keys).to contain_exactly(:constant_path, :body)
        expect(a_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(a_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(a_class, :body).size).to eq(1)

        expect(a_class_scope[:kind]).to eq(:scope)
        expect(a_class_scope[:line]).to eql(5)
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

        expect(f_method[:kind]).to eq(:method_definition)
        expect(f_method[:line]).to eql(6)
        expect(f_method[:fields].compact.size).to eq(4)
        expect(f_method[:fields].fetch(:name)).to eq(:f)
        expect(f_method[:fields].fetch(:kind)).to eq(:def)
        expect(f_method[:fields].fetch(:forwarding)).to be(false)
        expect(f_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(f_method).keys).to contain_exactly(*f_method_block_names)
        expect(f_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(f_method, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(f_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(f_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(f_method[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(f_method, :keyword_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(6)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(parameter_node2).keys).to contain_exactly(:value)
        expect(parameter_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node2, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(children(f_method, :body).size).to eq(1)

        expect(f_method_scope[:kind]).to eq(:scope)
        expect(f_method_scope[:line]).to eql(6)
        expect(f_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method_scope).keys).to contain_exactly(:variables, :body)
        expect(f_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:B>")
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
        expect(k_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(k_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value)).to be_empty
        expect(f_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(f_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(6)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(f_method2[:kind]).to eq(:method_definition)
        expect(f_method2[:line]).to eql(6)
        expect(f_method2[:fields].compact.size).to eq(4)
        expect(f_method2[:fields].fetch(:name)).to eq(:f)
        expect(f_method2[:fields].fetch(:kind)).to eq(:def)
        expect(f_method2[:fields].fetch(:forwarding)).to be(false)
        expect(f_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(f_method2).keys).to contain_exactly(*f_method_block_names)
        expect(f_method2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(f_method2, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(6)
        expect(local_variable_read_node3[:fields].compact.size).to eq(1)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(f_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(f_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(6)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(f_method2[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(f_method2, :keyword_parameters).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(6)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(k_definition2.fetch(:id))
        expect(populated_blocks(parameter_node4).keys).to contain_exactly(:value)
        expect(parameter_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node4, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(6)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(children(f_method2, :body).size).to eq(1)

        expect(f_method2_scope[:kind]).to eq(:scope)
        expect(f_method2_scope[:line]).to eql(6)
        expect(f_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(f_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method2_scope, :variables).size).to eq(4)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:C>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(a_definition2[:kind]).to eq(:variable_definition)
        expect(a_definition2[:line]).to be_nil
        expect(a_definition2[:fields].compact.size).to eq(2)
        expect(a_definition2[:fields].fetch(:name)).to eq(:a)
        expect(a_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition2)).to be_empty

        expect(k_definition2[:kind]).to eq(:variable_definition)
        expect(k_definition2[:line]).to be_nil
        expect(k_definition2[:fields].compact.size).to eq(2)
        expect(k_definition2[:fields].fetch(:name)).to eq(:k)
        expect(k_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(k_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value2)).to be_empty
        expect(f_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(f_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(6)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(k_definition2.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(b_class[:kind]).to eq(:class)
        expect(b_class[:line]).to eql(8)
        expect(b_class[:fields].compact.size).to eq(1)
        expect(b_class[:fields].fetch(:ancestors)).to eq(%i[B A Object BasicObject])
        expect(populated_blocks(b_class).keys).to contain_exactly(:constant_path, :body)
        expect(b_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(b_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(8)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(b_class, :body).size).to eq(1)

        expect(b_class_scope[:kind]).to eq(:scope)
        expect(b_class_scope[:line]).to eql(8)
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
        expect(children(b_class_scope, :body).size).to eq(1)

        expect(f_method3[:kind]).to eq(:method_definition)
        expect(f_method3[:line]).to eql(9)
        expect(f_method3[:fields].compact.size).to eq(4)
        expect(f_method3[:fields].fetch(:name)).to eq(:f)
        expect(f_method3[:fields].fetch(:kind)).to eq(:def)
        expect(f_method3[:fields].fetch(:forwarding)).to be(true)
        expect(f_method3[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(f_method3).keys).to contain_exactly(*f_method3_block_names)
        expect(f_method3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(f_method3, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(9)
        expect(local_variable_read_node5[:fields].compact.size).to eq(1)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(f_method3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(f_method3, :positional_parameters).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to be_nil
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(f_method3[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(f_method3, :keyword_parameters).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to be_nil
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(k_definition3.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(f_method3[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(f_method3, :block_parameter).size).to eq(1)

        expect(parameter_node7[:kind]).to eq(:parameter)
        expect(parameter_node7[:line]).to be_nil
        expect(parameter_node7[:fields].compact.size).to eq(1)
        expect(parameter_node7[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(parameter_node7)).to be_empty
        expect(children(f_method3, :body).size).to eq(1)

        expect(f_method3_scope[:kind]).to eq(:scope)
        expect(f_method3_scope[:line]).to eql(9)
        expect(f_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(f_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method3_scope, :variables).size).to eq(5)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value3)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value5)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value4)).to be_empty

        expect(k_definition3[:kind]).to eq(:variable_definition)
        expect(k_definition3[:line]).to be_nil
        expect(k_definition3[:fields].compact.size).to eq(2)
        expect(k_definition3[:fields].fetch(:name)).to eq(:k)
        expect(k_definition3[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(k_definition3)).to be_empty
        expect(children(f_method3_scope, :body).size).to eq(1)

        expect(super_node[:kind]).to eq(:super)
        expect(super_node[:line]).to eql(9)
        expect(super_node[:fields].compact.size).to eq(3)
        expect(super_node[:fields].fetch(:forwarding)).to be(true)
        expect(super_node[:fields].fetch(:callee)).to eql(f_method.fetch(:id))
        expect(super_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(super_node).keys).to contain_exactly(:arguments)
        expect(super_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(super_node, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(9)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(a_definition.fetch(:id))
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
        expect(argument_node2[:fields].compact.size).to eq(2)
        expect(argument_node2[:fields].fetch(:name)).to eq(:k)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(9)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(k_definition3.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node7)).to be_empty

        expect(c_class[:kind]).to eq(:class)
        expect(c_class[:line]).to eql(11)
        expect(c_class[:fields].compact.size).to eq(1)
        expect(c_class[:fields].fetch(:ancestors)).to eq(%i[C A Object BasicObject])
        expect(populated_blocks(c_class).keys).to contain_exactly(:constant_path, :body)
        expect(c_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(c_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(11)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:C)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(children(c_class, :body).size).to eq(1)

        expect(c_class_scope[:kind]).to eq(:scope)
        expect(c_class_scope[:line]).to eql(11)
        expect(c_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(c_class_scope).keys).to contain_exactly(:variables, :body)
        expect(c_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(c_class_scope, :variables).size).to eq(1)

        expect(self_definition4[:kind]).to eq(:variable_definition)
        expect(self_definition4[:line]).to be_nil
        expect(self_definition4[:fields].compact.size).to eq(2)
        expect(self_definition4[:fields].fetch(:name)).to eq(:self)
        expect(self_definition4[:fields].fetch(:type)).to eq(:"#<Class:C>")
        expect(populated_blocks(self_definition4)).to be_empty
        expect(children(c_class_scope, :body).size).to eq(1)

        expect(f_method4[:kind]).to eq(:method_definition)
        expect(f_method4[:line]).to eql(12)
        expect(f_method4[:fields].compact.size).to eq(4)
        expect(f_method4[:fields].fetch(:name)).to eq(:f)
        expect(f_method4[:fields].fetch(:kind)).to eq(:def)
        expect(f_method4[:fields].fetch(:forwarding)).to be(true)
        expect(f_method4[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(f_method4).keys).to contain_exactly(*f_method4_block_names)
        expect(f_method4[:blocks][:receiver][:reachable]).to be_nil
        expect(children(f_method4, :receiver).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(12)
        expect(local_variable_read_node8[:fields].compact.size).to eq(1)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(self_definition4.fetch(:id))
        expect(populated_blocks(local_variable_read_node8)).to be_empty
        expect(f_method4[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(f_method4, :positional_parameters).size).to eq(1)

        expect(parameter_node8[:kind]).to eq(:parameter)
        expect(parameter_node8[:line]).to be_nil
        expect(parameter_node8[:fields].compact.size).to eq(1)
        expect(parameter_node8[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(parameter_node8)).to be_empty
        expect(f_method4[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(f_method4, :block_parameter).size).to eq(1)

        expect(parameter_node9[:kind]).to eq(:parameter)
        expect(parameter_node9[:line]).to be_nil
        expect(parameter_node9[:fields].compact.size).to eq(1)
        expect(parameter_node9[:fields].fetch(:variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(parameter_node9)).to be_empty
        expect(children(f_method4, :body).size).to eq(1)

        expect(f_method4_scope[:kind]).to eq(:scope)
        expect(f_method4_scope[:line]).to eql(12)
        expect(f_method4_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method4_scope).keys).to contain_exactly(:variables, :body)
        expect(f_method4_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method4_scope, :variables).size).to eq(4)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:C>")
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value6)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value8)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value7)).to be_empty
        expect(children(f_method4_scope, :body).size).to eq(1)

        expect(super_node2[:kind]).to eq(:super)
        expect(super_node2[:line]).to eql(12)
        expect(super_node2[:fields].compact.size).to eq(3)
        expect(super_node2[:fields].fetch(:forwarding)).to be(true)
        expect(super_node2[:fields].fetch(:callee)).to eql(f_method2.fetch(:id))
        expect(super_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(super_node2).keys).to contain_exactly(:arguments)
        expect(super_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(super_node2, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(12)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(12)
        expect(local_variable_read_node9[:fields].compact.size).to eq(2)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(return_value7.fetch(:id))
        expect(local_variable_read_node9[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node9)).to be_empty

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

        expect(f_call[:kind]).to eq(:call)
        expect(f_call[:line]).to eql(14)
        expect(f_call[:fields].compact.size).to eq(6)
        expect(f_call[:fields].fetch(:name)).to eq(:f)
        expect(f_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(f_call[:fields].fetch(:forwarding)).to be(false)
        expect(f_call[:fields].fetch(:attribute_write)).to be(false)
        expect(f_call[:fields].fetch(:callee)).to eql(f_method3.fetch(:id))
        expect(f_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(f_call).keys).to contain_exactly(:receiver, :arguments)
        expect(f_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(f_call, :receiver).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(14)
        expect(constant_read_node4[:fields].compact.size).to eq(4)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node4[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(constant_read_node4[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(f_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(f_call, :arguments).size).to eq(2)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(14)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(14)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(14)
        expect(argument_node5[:fields].compact.size).to eq(2)
        expect(argument_node5[:fields].fetch(:name)).to eq(:k)
        expect(argument_node5[:fields].fetch(:parameter)).to eql(k_definition3.fetch(:id))
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(14)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node)).to be_empty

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

        expect(f_call2[:kind]).to eq(:call)
        expect(f_call2[:line]).to eql(15)
        expect(f_call2[:fields].compact.size).to eq(6)
        expect(f_call2[:fields].fetch(:name)).to eq(:f)
        expect(f_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(f_call2[:fields].fetch(:forwarding)).to be(false)
        expect(f_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(f_call2[:fields].fetch(:callee)).to eql(f_method4.fetch(:id))
        expect(f_call2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(f_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(f_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(f_call2, :receiver).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(15)
        expect(constant_read_node5[:fields].compact.size).to eq(4)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:C)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node5[:fields].fetch(:type)).to eq(:"#<Class:C>")
        expect(constant_read_node5[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node5)).to be_empty
        expect(f_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(f_call2, :arguments).size).to eq(1)

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(15)
        expect(argument_node6[:fields].compact.size).to eq(1)
        expect(argument_node6[:fields].fetch(:parameter)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(15)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node4)).to be_empty
      end
    end

    context "with super without a block in methods given a block, no block and a block in a named parameter" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.y = yield(1)
        end
        class B < A
          def self.y = super
        end
        class C < A
          def self.y(&b) = (b = nil; super)
        end
        a = B.y { |x| x }
        b = B.y
        c = C.y { |x| 2.5 }
      RUBY

      let(:a_class) { statements.fetch(2) }
      let(:a_class_scope) { children(a_class, :body).fetch(0) }
      let(:y_method) { children(a_class_scope, :body).fetch(0) }
      let(:y_method_scope) { children(y_method, :body).fetch(0) }
      let(:return_value) { children(y_method_scope, :variables).fetch(1) }
      let(:self_definition2) { children(a_class_scope, :variables).fetch(0) }
      let(:return_value2) { children(y_method_scope, :variables).fetch(2) }
      let(:y_method2) { children(a_class_scope, :body).fetch(1) }
      let(:y_method2_scope) { children(y_method2, :body).fetch(0) }
      let(:return_value3) { children(y_method2_scope, :variables).fetch(1) }
      let(:return_value4) { children(y_method2_scope, :variables).fetch(2) }
      let(:write_a) { statements.fetch(5) }
      let(:y_call) { children(write_a, :value).fetch(0) }
      let(:block_node) { children(y_call, :block).fetch(0) }
      let(:y_method3) { children(a_class_scope, :body).fetch(2) }
      let(:y_method3_scope) { children(y_method3, :body).fetch(0) }
      let(:return_value5) { children(y_method3_scope, :variables).fetch(1) }
      let(:return_value6) { children(y_method3_scope, :variables).fetch(2) }
      let(:write_c) { statements.fetch(7) }
      let(:y_call2) { children(write_c, :value).fetch(0) }
      let(:block_node2) { children(y_call2, :block).fetch(0) }
      let(:b_class) { statements.fetch(3) }
      let(:b_class_scope) { children(b_class, :body).fetch(0) }
      let(:y_method4) { children(b_class_scope, :body).fetch(0) }
      let(:y_method4_scope) { children(y_method4, :body).fetch(0) }
      let(:return_value7) { children(y_method4_scope, :variables).fetch(1) }
      let(:self_definition3) { children(b_class_scope, :variables).fetch(0) }
      let(:return_value8) { children(y_method4_scope, :variables).fetch(2) }
      let(:y_method5) { children(b_class_scope, :body).fetch(1) }
      let(:y_method5_scope) { children(y_method5, :body).fetch(0) }
      let(:return_value9) { children(y_method5_scope, :variables).fetch(1) }
      let(:return_value10) { children(y_method5_scope, :variables).fetch(2) }
      let(:c_class) { statements.fetch(4) }
      let(:c_class_scope) { children(c_class, :body).fetch(0) }
      let(:y_method6) { children(c_class_scope, :body).fetch(0) }
      let(:y_method6_scope) { children(y_method6, :body).fetch(0) }
      let(:return_value11) { children(y_method6_scope, :variables).fetch(2) }
      let(:self_definition4) { children(c_class_scope, :variables).fetch(0) }
      let(:b_definition) { children(y_method6_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value12) { children(block_scope, :variables).fetch(1) }
      let(:x_definition) { children(block_scope, :variables).fetch(0) }
      let(:b_definition2) { variable_definitions.fetch(2) }
      let(:c_definition) { variable_definitions.fetch(3) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value13) { children(block_node2_scope, :variables).fetch(1) }
      let(:x_definition2) { children(block_node2_scope, :variables).fetch(0) }
      let(:write_b) { statements.fetch(6) }
      let(:constant_read_node) { children(a_class, :constant_path).fetch(0) }
      let(:local_variable_read_node) { children(y_method, :receiver).fetch(0) }
      let(:parameter_node) { children(y_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(y_method_scope, :variables).fetch(0) }
      let(:yield_node) { children(y_method_scope, :body).fetch(0) }
      let(:argument_node) { children(yield_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:local_variable_read_node2) { children(y_method2, :receiver).fetch(0) }
      let(:parameter_node2) { children(y_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node2) { children(y_method2_scope, :variables).fetch(0) }
      let(:yield_node2) { children(y_method2_scope, :body).fetch(0) }
      let(:argument_node2) { children(yield_node2, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_read_node3) { children(y_method3, :receiver).fetch(0) }
      let(:parameter_node3) { children(y_method3, :block_parameter).fetch(0) }
      let(:variable_definition_node3) { children(y_method3_scope, :variables).fetch(0) }
      let(:yield_node3) { children(y_method3_scope, :body).fetch(0) }
      let(:argument_node3) { children(yield_node3, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node3, :value).fetch(0) }
      let(:constant_read_node2) { children(b_class, :constant_path).fetch(0) }
      let(:local_variable_read_node4) { children(y_method4, :receiver).fetch(0) }
      let(:parameter_node4) { children(y_method4, :block_parameter).fetch(0) }
      let(:variable_definition_node4) { children(y_method4_scope, :variables).fetch(0) }
      let(:super_node) { children(y_method4_scope, :body).fetch(0) }
      let(:local_variable_read_node5) { children(y_method5, :receiver).fetch(0) }
      let(:parameter_node5) { children(y_method5, :block_parameter).fetch(0) }
      let(:variable_definition_node5) { children(y_method5_scope, :variables).fetch(0) }
      let(:super_node2) { children(y_method5_scope, :body).fetch(0) }
      let(:constant_read_node3) { children(c_class, :constant_path).fetch(0) }
      let(:local_variable_read_node6) { children(y_method6, :receiver).fetch(0) }
      let(:parameter_node6) { children(y_method6, :block_parameter).fetch(0) }
      let(:variable_definition_node6) { children(y_method6_scope, :variables).fetch(0) }
      let(:write_node) { children(y_method6_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:nil_node) { children(write_node, :value).fetch(0) }
      let(:super_node3) { children(y_method6_scope, :body).fetch(1) }
      let(:local_variable_target_node2) { children(write_a, :target).fetch(0) }
      let(:constant_read_node4) { children(y_call, :receiver).fetch(0) }
      let(:parameter_node7) { children(block_node, :positional_parameters).fetch(0) }
      let(:local_variable_read_node7) { children(block_scope, :body).fetch(0) }
      let(:local_variable_target_node3) { children(write_b, :target).fetch(0) }
      let(:call_node) { children(write_b, :value).fetch(0) }
      let(:constant_read_node5) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_target_node4) { children(write_c, :target).fetch(0) }
      let(:constant_read_node6) { children(y_call2, :receiver).fetch(0) }
      let(:parameter_node8) { children(block_node2, :positional_parameters).fetch(0) }
      let(:float_node) { children(block_node2_scope, :body).fetch(0) }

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
        expect(a_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition2[:kind]).to eq(:variable_definition)
        expect(b_definition2[:line]).to be_nil
        expect(b_definition2[:fields].compact.size).to eq(2)
        expect(b_definition2[:fields].fetch(:name)).to eq(:b)
        expect(b_definition2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(b_definition2)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(c_definition)).to be_empty
        expect(statements.drop(2).size).to eq(6)

        expect(a_class[:kind]).to eq(:class)
        expect(a_class[:line]).to eql(5)
        expect(a_class[:fields].compact.size).to eq(1)
        expect(a_class[:fields].fetch(:ancestors)).to eq(%i[A Object BasicObject])
        expect(populated_blocks(a_class).keys).to contain_exactly(:constant_path, :body)
        expect(a_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(a_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(a_class, :body).size).to eq(1)

        expect(a_class_scope[:kind]).to eq(:scope)
        expect(a_class_scope[:line]).to eql(5)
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
        expect(children(a_class_scope, :body).size).to eq(3)

        expect(y_method[:kind]).to eq(:method_definition)
        expect(y_method[:line]).to eql(6)
        expect(y_method[:fields].compact.size).to eq(4)
        expect(y_method[:fields].fetch(:name)).to eq(:y)
        expect(y_method[:fields].fetch(:kind)).to eq(:def)
        expect(y_method[:fields].fetch(:forwarding)).to be(false)
        expect(y_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(y_method).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(y_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_method, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(y_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(children(y_method, :body).size).to eq(1)

        expect(y_method_scope[:kind]).to eq(:scope)
        expect(y_method_scope[:line]).to eql(6)
        expect(y_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(y_method_scope).keys).to contain_exactly(:variables, :body)
        expect(y_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value2)).to be_empty
        expect(y_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method_scope, :body).size).to eq(1)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(6)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value2.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to be_empty
        expect(yield_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(yield_node).keys).to contain_exactly(:arguments)
        expect(yield_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(6)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(y_method2[:kind]).to eq(:method_definition)
        expect(y_method2[:line]).to eql(6)
        expect(y_method2[:fields].compact.size).to eq(4)
        expect(y_method2[:fields].fetch(:name)).to eq(:y)
        expect(y_method2[:fields].fetch(:kind)).to eq(:def)
        expect(y_method2[:fields].fetch(:forwarding)).to be(false)
        expect(y_method2[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(y_method2).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(y_method2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_method2, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(6)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(y_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y_method2, :block_parameter).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to be_nil
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(children(y_method2, :body).size).to eq(1)

        expect(y_method2_scope[:kind]).to eq(:scope)
        expect(y_method2_scope[:line]).to eql(6)
        expect(y_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(y_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(y_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(return_value4)).to be_empty
        expect(y_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method2_scope, :body).size).to eq(1)

        expect(yield_node2[:kind]).to eq(:yield)
        expect(yield_node2[:line]).to eql(6)
        expect(yield_node2[:fields].compact.size).to eq(3)
        expect(yield_node2[:fields].fetch(:block_parameter)).to eql(return_value4.fetch(:id))
        expect(yield_node2[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(yield_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(yield_node2).keys).to contain_exactly(:arguments)
        expect(yield_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(6)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(6)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(y_method3[:kind]).to eq(:method_definition)
        expect(y_method3[:line]).to eql(6)
        expect(y_method3[:fields].compact.size).to eq(4)
        expect(y_method3[:fields].fetch(:name)).to eq(:y)
        expect(y_method3[:fields].fetch(:kind)).to eq(:def)
        expect(y_method3[:fields].fetch(:forwarding)).to be(false)
        expect(y_method3[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(y_method3).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(y_method3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_method3, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(6)
        expect(local_variable_read_node3[:fields].compact.size).to eq(1)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(y_method3[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y_method3, :block_parameter).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to be_nil
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(children(y_method3, :body).size).to eq(1)

        expect(y_method3_scope[:kind]).to eq(:scope)
        expect(y_method3_scope[:line]).to eql(6)
        expect(y_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(y_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(y_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y_method3_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:C>")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value5)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(return_value6)).to be_empty
        expect(y_method3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method3_scope, :body).size).to eq(1)

        expect(yield_node3[:kind]).to eq(:yield)
        expect(yield_node3[:line]).to eql(6)
        expect(yield_node3[:fields].compact.size).to eq(3)
        expect(yield_node3[:fields].fetch(:block_parameter)).to eql(return_value6.fetch(:id))
        expect(yield_node3[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(yield_node3[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(yield_node3).keys).to contain_exactly(:arguments)
        expect(yield_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node3, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(6)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(6)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(b_class[:kind]).to eq(:class)
        expect(b_class[:line]).to eql(8)
        expect(b_class[:fields].compact.size).to eq(1)
        expect(b_class[:fields].fetch(:ancestors)).to eq(%i[B A Object BasicObject])
        expect(populated_blocks(b_class).keys).to contain_exactly(:constant_path, :body)
        expect(b_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(b_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(8)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(b_class, :body).size).to eq(1)

        expect(b_class_scope[:kind]).to eq(:scope)
        expect(b_class_scope[:line]).to eql(8)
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

        expect(y_method4[:kind]).to eq(:method_definition)
        expect(y_method4[:line]).to eql(9)
        expect(y_method4[:fields].compact.size).to eq(4)
        expect(y_method4[:fields].fetch(:name)).to eq(:y)
        expect(y_method4[:fields].fetch(:kind)).to eq(:def)
        expect(y_method4[:fields].fetch(:forwarding)).to be(false)
        expect(y_method4[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(y_method4).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(y_method4[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_method4, :receiver).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(9)
        expect(local_variable_read_node4[:fields].compact.size).to eq(1)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(y_method4[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y_method4, :block_parameter).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to be_nil
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(y_method4[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method4, :body).size).to eq(1)

        expect(y_method4_scope[:kind]).to eq(:scope)
        expect(y_method4_scope[:line]).to eql(9)
        expect(y_method4_scope[:fields].compact).to be_empty
        expect(populated_blocks(y_method4_scope).keys).to contain_exactly(:variables, :body)
        expect(y_method4_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y_method4_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value7)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value8)).to be_empty
        expect(y_method4_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method4_scope, :body).size).to eq(1)

        expect(super_node[:kind]).to eq(:super)
        expect(super_node[:line]).to eql(9)
        expect(super_node[:fields].compact.size).to eq(3)
        expect(super_node[:fields].fetch(:forwarding)).to be(false)
        expect(super_node[:fields].fetch(:callee)).to eql(y_method.fetch(:id))
        expect(super_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(super_node)).to be_empty

        expect(y_method5[:kind]).to eq(:method_definition)
        expect(y_method5[:line]).to eql(9)
        expect(y_method5[:fields].compact.size).to eq(4)
        expect(y_method5[:fields].fetch(:name)).to eq(:y)
        expect(y_method5[:fields].fetch(:kind)).to eq(:def)
        expect(y_method5[:fields].fetch(:forwarding)).to be(false)
        expect(y_method5[:fields].fetch(:return_variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(y_method5).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(y_method5[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_method5, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(9)
        expect(local_variable_read_node5[:fields].compact.size).to eq(1)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(y_method5[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y_method5, :block_parameter).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to be_nil
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(y_method5[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method5, :body).size).to eq(1)

        expect(y_method5_scope[:kind]).to eq(:scope)
        expect(y_method5_scope[:line]).to eql(9)
        expect(y_method5_scope[:fields].compact).to be_empty
        expect(populated_blocks(y_method5_scope).keys).to contain_exactly(:variables, :body)
        expect(y_method5_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y_method5_scope, :variables).size).to eq(3)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact.size).to eq(1)
        expect(return_value9[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value9)).to be_empty

        expect(return_value10[:kind]).to eq(:variable_definition)
        expect(return_value10[:line]).to be_nil
        expect(return_value10[:fields].compact.size).to eq(1)
        expect(return_value10[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(return_value10)).to be_empty
        expect(y_method5_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method5_scope, :body).size).to eq(1)

        expect(super_node2[:kind]).to eq(:super)
        expect(super_node2[:line]).to eql(9)
        expect(super_node2[:fields].compact.size).to eq(3)
        expect(super_node2[:fields].fetch(:forwarding)).to be(false)
        expect(super_node2[:fields].fetch(:callee)).to eql(y_method2.fetch(:id))
        expect(super_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(super_node2)).to be_empty

        expect(c_class[:kind]).to eq(:class)
        expect(c_class[:line]).to eql(11)
        expect(c_class[:fields].compact.size).to eq(1)
        expect(c_class[:fields].fetch(:ancestors)).to eq(%i[C A Object BasicObject])
        expect(populated_blocks(c_class).keys).to contain_exactly(:constant_path, :body)
        expect(c_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(c_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(11)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:C)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(children(c_class, :body).size).to eq(1)

        expect(c_class_scope[:kind]).to eq(:scope)
        expect(c_class_scope[:line]).to eql(11)
        expect(c_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(c_class_scope).keys).to contain_exactly(:variables, :body)
        expect(c_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(c_class_scope, :variables).size).to eq(1)

        expect(self_definition4[:kind]).to eq(:variable_definition)
        expect(self_definition4[:line]).to be_nil
        expect(self_definition4[:fields].compact.size).to eq(2)
        expect(self_definition4[:fields].fetch(:name)).to eq(:self)
        expect(self_definition4[:fields].fetch(:type)).to eq(:"#<Class:C>")
        expect(populated_blocks(self_definition4)).to be_empty
        expect(children(c_class_scope, :body).size).to eq(1)

        expect(y_method6[:kind]).to eq(:method_definition)
        expect(y_method6[:line]).to eql(12)
        expect(y_method6[:fields].compact.size).to eq(4)
        expect(y_method6[:fields].fetch(:name)).to eq(:y)
        expect(y_method6[:fields].fetch(:kind)).to eq(:def)
        expect(y_method6[:fields].fetch(:forwarding)).to be(false)
        expect(y_method6[:fields].fetch(:return_variable)).to eql(return_value11.fetch(:id))
        expect(populated_blocks(y_method6).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(y_method6[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_method6, :receiver).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(12)
        expect(local_variable_read_node6[:fields].compact.size).to eq(1)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(self_definition4.fetch(:id))
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(y_method6[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y_method6, :block_parameter).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to eql(12)
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(children(y_method6, :body).size).to eq(1)

        expect(y_method6_scope[:kind]).to eq(:scope)
        expect(y_method6_scope[:line]).to eql(12)
        expect(y_method6_scope[:fields].compact).to be_empty
        expect(populated_blocks(y_method6_scope).keys).to contain_exactly(:variables, :body)
        expect(y_method6_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y_method6_scope, :variables).size).to eq(3)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:C>")
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]?")
        expect(populated_blocks(b_definition)).to be_empty

        expect(return_value11[:kind]).to eq(:variable_definition)
        expect(return_value11[:line]).to be_nil
        expect(return_value11[:fields].compact.size).to eq(1)
        expect(return_value11[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value11)).to be_empty
        expect(y_method6_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method6_scope, :body).size).to eq(2)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(12)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(12)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(12)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(super_node3[:kind]).to eq(:super)
        expect(super_node3[:line]).to eql(12)
        expect(super_node3[:fields].compact.size).to eq(3)
        expect(super_node3[:fields].fetch(:forwarding)).to be(false)
        expect(super_node3[:fields].fetch(:callee)).to eql(y_method3.fetch(:id))
        expect(super_node3[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(super_node3)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(14)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(14)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_a, :value).size).to eq(1)

        expect(y_call[:kind]).to eq(:call)
        expect(y_call[:line]).to eql(14)
        expect(y_call[:fields].compact.size).to eq(6)
        expect(y_call[:fields].fetch(:name)).to eq(:y)
        expect(y_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(y_call[:fields].fetch(:forwarding)).to be(false)
        expect(y_call[:fields].fetch(:attribute_write)).to be(false)
        expect(y_call[:fields].fetch(:callee)).to eql(y_method5.fetch(:id))
        expect(y_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(y_call).keys).to contain_exactly(:receiver, :block)
        expect(y_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_call, :receiver).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(14)
        expect(constant_read_node4[:fields].compact.size).to eq(4)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node4[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(constant_read_node4[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(children(y_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(14)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value12.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node7[:kind]).to eq(:parameter)
        expect(parameter_node7[:line]).to eql(14)
        expect(parameter_node7[:fields].compact.size).to eq(1)
        expect(parameter_node7[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node7)).to be_empty
        expect(block_node[:blocks][:body][:reachable]).to be_nil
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

        expect(return_value12[:kind]).to eq(:variable_definition)
        expect(return_value12[:line]).to be_nil
        expect(return_value12[:fields].compact.size).to eq(1)
        expect(return_value12[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value12)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(14)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node7)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(15)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(15)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(b_definition2.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_b, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(15)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:y)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(y_method4.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(15)
        expect(constant_read_node5[:fields].compact.size).to eq(4)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node5[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(constant_read_node5[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node5)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(16)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(16)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_c, :value).size).to eq(1)

        expect(y_call2[:kind]).to eq(:call)
        expect(y_call2[:line]).to eql(16)
        expect(y_call2[:fields].compact.size).to eq(6)
        expect(y_call2[:fields].fetch(:name)).to eq(:y)
        expect(y_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(y_call2[:fields].fetch(:forwarding)).to be(false)
        expect(y_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(y_call2[:fields].fetch(:callee)).to eql(y_method6.fetch(:id))
        expect(y_call2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(y_call2).keys).to contain_exactly(:receiver, :block)
        expect(y_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_call2, :receiver).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(16)
        expect(constant_read_node6[:fields].compact.size).to eq(4)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:C)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node6[:fields].fetch(:type)).to eq(:"#<Class:C>")
        expect(constant_read_node6[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node6)).to be_empty
        expect(children(y_call2, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(16)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value13.fetch(:id))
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
        expect(x_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(return_value13[:kind]).to eq(:variable_definition)
        expect(return_value13[:line]).to be_nil
        expect(return_value13[:fields].compact.size).to eq(1)
        expect(return_value13[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value13)).to be_empty
        expect(block_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(16)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node)).to be_empty
      end
    end

    context "with super without a block in methods given a Proc that may be nil and an integer with &" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.y = yield(1)
        end
        class B < A
          def self.y = super
        end
        t = true
        l = (t ? ->(x) { x } : nil)
        a = B.y(&l)
        b = B.y(&1)
      RUBY

      let(:a_class) { statements.fetch(2) }
      let(:a_class_scope) { children(a_class, :body).fetch(0) }
      let(:y_method) { children(a_class_scope, :body).fetch(0) }
      let(:y_method_scope) { children(y_method, :body).fetch(0) }
      let(:return_value) { children(y_method_scope, :variables).fetch(1) }
      let(:self_definition2) { children(a_class_scope, :variables).fetch(0) }
      let(:return_value2) { children(y_method_scope, :variables).fetch(2) }
      let(:write_l) { statements.fetch(5) }
      let(:conditional) { children(write_l, :value).fetch(0) }
      let(:lambda_node) { children(conditional, :statements).fetch(0) }
      let(:y_method2) { children(a_class_scope, :body).fetch(1) }
      let(:y_method2_scope) { children(y_method2, :body).fetch(0) }
      let(:return_value3) { children(y_method2_scope, :variables).fetch(1) }
      let(:return_value4) { children(y_method2_scope, :variables).fetch(2) }
      let(:b_class) { statements.fetch(3) }
      let(:b_class_scope) { children(b_class, :body).fetch(0) }
      let(:y_method3) { children(b_class_scope, :body).fetch(0) }
      let(:y_method3_scope) { children(y_method3, :body).fetch(0) }
      let(:return_value5) { children(y_method3_scope, :variables).fetch(1) }
      let(:self_definition3) { children(b_class_scope, :variables).fetch(0) }
      let(:return_value6) { children(y_method3_scope, :variables).fetch(2) }
      let(:y_method4) { children(b_class_scope, :body).fetch(1) }
      let(:y_method4_scope) { children(y_method4, :body).fetch(0) }
      let(:return_value7) { children(y_method4_scope, :variables).fetch(1) }
      let(:return_value8) { children(y_method4_scope, :variables).fetch(2) }
      let(:t_definition) { variable_definitions.fetch(1) }
      let(:l_definition) { variable_definitions.fetch(2) }
      let(:lambda_scope) { children(lambda_node, :body).fetch(0) }
      let(:return_value9) { children(lambda_scope, :variables).fetch(1) }
      let(:x_definition) { children(lambda_scope, :variables).fetch(0) }
      let(:a_definition) { variable_definitions.fetch(3) }
      let(:b_definition) { variable_definitions.fetch(4) }
      let(:write_t) { statements.fetch(4) }
      let(:write_a) { statements.fetch(6) }
      let(:y_call) { children(write_a, :value).fetch(0) }
      let(:write_b) { statements.fetch(7) }
      let(:y_call2) { children(write_b, :value).fetch(0) }
      let(:constant_read_node) { children(a_class, :constant_path).fetch(0) }
      let(:local_variable_read_node) { children(y_method, :receiver).fetch(0) }
      let(:parameter_node) { children(y_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(y_method_scope, :variables).fetch(0) }
      let(:yield_node) { children(y_method_scope, :body).fetch(0) }
      let(:argument_node) { children(yield_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:local_variable_read_node2) { children(y_method2, :receiver).fetch(0) }
      let(:parameter_node2) { children(y_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node2) { children(y_method2_scope, :variables).fetch(0) }
      let(:yield_node2) { children(y_method2_scope, :body).fetch(0) }
      let(:argument_node2) { children(yield_node2, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }
      let(:constant_read_node2) { children(b_class, :constant_path).fetch(0) }
      let(:local_variable_read_node3) { children(y_method3, :receiver).fetch(0) }
      let(:parameter_node3) { children(y_method3, :block_parameter).fetch(0) }
      let(:variable_definition_node3) { children(y_method3_scope, :variables).fetch(0) }
      let(:super_node) { children(y_method3_scope, :body).fetch(0) }
      let(:local_variable_read_node4) { children(y_method4, :receiver).fetch(0) }
      let(:parameter_node4) { children(y_method4, :block_parameter).fetch(0) }
      let(:variable_definition_node4) { children(y_method4_scope, :variables).fetch(0) }
      let(:super_node2) { children(y_method4_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_l, :target).fetch(0) }
      let(:local_variable_read_node5) { children(conditional, :predicate).fetch(0) }
      let(:nil_node) { children(conditional, :subsequent).fetch(0) }
      let(:parameter_node5) { children(lambda_node, :positional_parameters).fetch(0) }
      let(:local_variable_read_node6) { children(lambda_scope, :body).fetch(0) }
      let(:local_variable_target_node3) { children(write_a, :target).fetch(0) }
      let(:constant_read_node3) { children(y_call, :receiver).fetch(0) }
      let(:block_argument_node) { children(y_call, :block).fetch(0) }
      let(:local_variable_read_node7) { children(block_argument_node, :expression).fetch(0) }
      let(:local_variable_target_node4) { children(write_b, :target).fetch(0) }
      let(:constant_read_node4) { children(y_call2, :receiver).fetch(0) }
      let(:block_argument_node2) { children(y_call2, :block).fetch(0) }
      let(:integer_node3) { children(block_argument_node2, :expression).fetch(0) }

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

        expect(l_definition[:kind]).to eq(:variable_definition)
        expect(l_definition[:line]).to be_nil
        expect(l_definition[:fields].compact.size).to eq(2)
        expect(l_definition[:fields].fetch(:name)).to eq(:l)
        expect(l_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]?")
        expect(populated_blocks(l_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(1)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(populated_blocks(b_definition)).to be_empty
        expect(statements.drop(2).size).to eq(6)

        expect(a_class[:kind]).to eq(:class)
        expect(a_class[:line]).to eql(5)
        expect(a_class[:fields].compact.size).to eq(1)
        expect(a_class[:fields].fetch(:ancestors)).to eq(%i[A Object BasicObject])
        expect(populated_blocks(a_class).keys).to contain_exactly(:constant_path, :body)
        expect(a_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(a_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(a_class, :body).size).to eq(1)

        expect(a_class_scope[:kind]).to eq(:scope)
        expect(a_class_scope[:line]).to eql(5)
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

        expect(y_method[:kind]).to eq(:method_definition)
        expect(y_method[:line]).to eql(6)
        expect(y_method[:fields].compact.size).to eq(4)
        expect(y_method[:fields].fetch(:name)).to eq(:y)
        expect(y_method[:fields].fetch(:kind)).to eq(:def)
        expect(y_method[:fields].fetch(:forwarding)).to be(false)
        expect(y_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(y_method).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(y_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_method, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(y_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(children(y_method, :body).size).to eq(1)

        expect(y_method_scope[:kind]).to eq(:scope)
        expect(y_method_scope[:line]).to eql(6)
        expect(y_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(y_method_scope).keys).to contain_exactly(:variables, :body)
        expect(y_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]?")
        expect(populated_blocks(return_value2)).to be_empty
        expect(y_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method_scope, :body).size).to eq(1)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(6)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value2.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to match([eql(lambda_node.fetch(:id))])
        expect(yield_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(yield_node).keys).to contain_exactly(:arguments)
        expect(yield_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(6)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(y_method2[:kind]).to eq(:method_definition)
        expect(y_method2[:line]).to eql(6)
        expect(y_method2[:fields].compact.size).to eq(4)
        expect(y_method2[:fields].fetch(:name)).to eq(:y)
        expect(y_method2[:fields].fetch(:kind)).to eq(:def)
        expect(y_method2[:fields].fetch(:forwarding)).to be(false)
        expect(y_method2[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(y_method2).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(y_method2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_method2, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(6)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(y_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y_method2, :block_parameter).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to be_nil
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(children(y_method2, :body).size).to eq(1)

        expect(y_method2_scope[:kind]).to eq(:scope)
        expect(y_method2_scope[:line]).to eql(6)
        expect(y_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(y_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(y_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact).to be_empty
        expect(populated_blocks(return_value3)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value4)).to be_empty
        expect(y_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method2_scope, :body).size).to eq(1)

        expect(yield_node2[:kind]).to eq(:yield)
        expect(yield_node2[:line]).to eql(6)
        expect(yield_node2[:fields].compact.size).to eq(2)
        expect(yield_node2[:fields].fetch(:block_parameter)).to eql(return_value4.fetch(:id))
        expect(yield_node2[:fields].fetch(:callees)).to be_empty
        expect(populated_blocks(yield_node2).keys).to contain_exactly(:arguments)
        expect(yield_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(6)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(6)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(b_class[:kind]).to eq(:class)
        expect(b_class[:line]).to eql(8)
        expect(b_class[:fields].compact.size).to eq(1)
        expect(b_class[:fields].fetch(:ancestors)).to eq(%i[B A Object BasicObject])
        expect(populated_blocks(b_class).keys).to contain_exactly(:constant_path, :body)
        expect(b_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(b_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(8)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(b_class, :body).size).to eq(1)

        expect(b_class_scope[:kind]).to eq(:scope)
        expect(b_class_scope[:line]).to eql(8)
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

        expect(y_method3[:kind]).to eq(:method_definition)
        expect(y_method3[:line]).to eql(9)
        expect(y_method3[:fields].compact.size).to eq(4)
        expect(y_method3[:fields].fetch(:name)).to eq(:y)
        expect(y_method3[:fields].fetch(:kind)).to eq(:def)
        expect(y_method3[:fields].fetch(:forwarding)).to be(false)
        expect(y_method3[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(y_method3).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(y_method3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_method3, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(9)
        expect(local_variable_read_node3[:fields].compact.size).to eq(1)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(y_method3[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y_method3, :block_parameter).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to be_nil
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(y_method3[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method3, :body).size).to eq(1)

        expect(y_method3_scope[:kind]).to eq(:scope)
        expect(y_method3_scope[:line]).to eql(9)
        expect(y_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(y_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(y_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y_method3_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value5)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]?")
        expect(populated_blocks(return_value6)).to be_empty
        expect(y_method3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method3_scope, :body).size).to eq(1)

        expect(super_node[:kind]).to eq(:super)
        expect(super_node[:line]).to eql(9)
        expect(super_node[:fields].compact.size).to eq(3)
        expect(super_node[:fields].fetch(:forwarding)).to be(false)
        expect(super_node[:fields].fetch(:callee)).to eql(y_method.fetch(:id))
        expect(super_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(super_node)).to be_empty

        expect(y_method4[:kind]).to eq(:method_definition)
        expect(y_method4[:line]).to eql(9)
        expect(y_method4[:fields].compact.size).to eq(4)
        expect(y_method4[:fields].fetch(:name)).to eq(:y)
        expect(y_method4[:fields].fetch(:kind)).to eq(:def)
        expect(y_method4[:fields].fetch(:forwarding)).to be(false)
        expect(y_method4[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(y_method4).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(y_method4[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_method4, :receiver).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(9)
        expect(local_variable_read_node4[:fields].compact.size).to eq(1)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(y_method4[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y_method4, :block_parameter).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to be_nil
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(y_method4[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method4, :body).size).to eq(1)

        expect(y_method4_scope[:kind]).to eq(:scope)
        expect(y_method4_scope[:line]).to eql(9)
        expect(y_method4_scope[:fields].compact).to be_empty
        expect(populated_blocks(y_method4_scope).keys).to contain_exactly(:variables, :body)
        expect(y_method4_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y_method4_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact).to be_empty
        expect(populated_blocks(return_value7)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value8)).to be_empty
        expect(y_method4_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method4_scope, :body).size).to eq(1)

        expect(super_node2[:kind]).to eq(:super)
        expect(super_node2[:line]).to eql(9)
        expect(super_node2[:fields].compact.size).to eq(2)
        expect(super_node2[:fields].fetch(:forwarding)).to be(false)
        expect(super_node2[:fields].fetch(:callee)).to eql(y_method2.fetch(:id))
        expect(populated_blocks(super_node2)).to be_empty

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(11)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(11)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(11)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_l[:kind]).to eq(:write)
        expect(write_l[:line]).to eql(12)
        expect(write_l[:fields].compact).to be_empty
        expect(populated_blocks(write_l).keys).to contain_exactly(:target, :value)
        expect(write_l[:blocks][:target][:reachable]).to be_nil
        expect(children(write_l, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(12)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(l_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_l, :value).size).to eq(1)

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(12)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]?")
        expect(populated_blocks(conditional).keys).to contain_exactly(:predicate, :subsequent, :statements)
        expect(conditional[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional, :predicate).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(12)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional, :subsequent).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(12)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty
        expect(conditional[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional, :statements).size).to eq(1)

        expect(lambda_node[:kind]).to eq(:lambda)
        expect(lambda_node[:line]).to eql(12)
        expect(lambda_node[:fields].compact.size).to eq(1)
        expect(lambda_node[:fields].fetch(:return_variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(lambda_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(lambda_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(lambda_node, :positional_parameters).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(12)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(lambda_node[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_node, :body).size).to eq(1)

        expect(lambda_scope[:kind]).to eq(:scope)
        expect(lambda_scope[:line]).to eql(12)
        expect(lambda_scope[:fields].compact).to be_empty
        expect(populated_blocks(lambda_scope).keys).to contain_exactly(:variables, :body)
        expect(lambda_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(lambda_scope, :variables).size).to eq(2)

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
        expect(lambda_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_scope, :body).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(12)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node6)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(13)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(13)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_a, :value).size).to eq(1)

        expect(y_call[:kind]).to eq(:call)
        expect(y_call[:line]).to eql(13)
        expect(y_call[:fields].compact.size).to eq(6)
        expect(y_call[:fields].fetch(:name)).to eq(:y)
        expect(y_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(y_call[:fields].fetch(:forwarding)).to be(false)
        expect(y_call[:fields].fetch(:attribute_write)).to be(false)
        expect(y_call[:fields].fetch(:callee)).to eql(y_method3.fetch(:id))
        expect(y_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(y_call).keys).to contain_exactly(:receiver, :block)
        expect(y_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_call, :receiver).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(13)
        expect(constant_read_node3[:fields].compact.size).to eq(4)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node3[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(constant_read_node3[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(y_call[:blocks][:block][:reachable]).to be_nil
        expect(children(y_call, :block).size).to eq(1)

        expect(block_argument_node[:kind]).to eq(:block_argument)
        expect(block_argument_node[:line]).to eql(13)
        expect(block_argument_node[:fields].compact).to be_empty
        expect(populated_blocks(block_argument_node).keys).to contain_exactly(:expression)
        expect(block_argument_node[:blocks][:expression][:reachable]).to be_nil
        expect(children(block_argument_node, :expression).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(13)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(l_definition.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]?")
        expect(populated_blocks(local_variable_read_node7)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(14)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(14)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_b, :value).size).to eq(1)

        expect(y_call2[:kind]).to eq(:call)
        expect(y_call2[:line]).to eql(14)
        expect(y_call2[:fields].compact.size).to eq(5)
        expect(y_call2[:fields].fetch(:name)).to eq(:y)
        expect(y_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(y_call2[:fields].fetch(:forwarding)).to be(false)
        expect(y_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(y_call2[:fields].fetch(:callee)).to eql(y_method4.fetch(:id))
        expect(populated_blocks(y_call2).keys).to contain_exactly(:receiver, :block)
        expect(y_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_call2, :receiver).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(14)
        expect(constant_read_node4[:fields].compact.size).to eq(4)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node4[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(constant_read_node4[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(y_call2[:blocks][:block][:reachable]).to be_nil
        expect(children(y_call2, :block).size).to eq(1)

        expect(block_argument_node2[:kind]).to eq(:block_argument)
        expect(block_argument_node2[:line]).to eql(14)
        expect(block_argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(block_argument_node2).keys).to contain_exactly(:expression)
        expect(block_argument_node2[:blocks][:expression][:reachable]).to be_nil
        expect(children(block_argument_node2, :expression).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(14)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
      end
    end

    context "with super with a block literal, with a Proc and nil given with & and with a block that breaks" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.y = yield(1)
        end
        class B < A
          def self.y = super { |x| 2.5 }
        end
        class C < A
          def self.y(&b) = super(&b)
        end
        class D < A
          def self.y = super(&nil)
        end
        class E < A
          def self.y = super { |x| break 1.5 }
        end
        d = B.y
        e = C.y { |x| x }
        f = D.y { |x| x }
        g = E.y
      RUBY

      let(:a_class) { statements.fetch(2) }
      let(:a_class_scope) { children(a_class, :body).fetch(0) }
      let(:y_method) { children(a_class_scope, :body).fetch(0) }
      let(:y_method_scope) { children(y_method, :body).fetch(0) }
      let(:return_value) { children(y_method_scope, :variables).fetch(1) }
      let(:self_definition2) { children(a_class_scope, :variables).fetch(0) }
      let(:return_value2) { children(y_method_scope, :variables).fetch(2) }
      let(:y_method2) { children(a_class_scope, :body).fetch(1) }
      let(:y_method2_scope) { children(y_method2, :body).fetch(0) }
      let(:return_value3) { children(y_method2_scope, :variables).fetch(1) }
      let(:return_value4) { children(y_method2_scope, :variables).fetch(2) }
      let(:b_class) { statements.fetch(3) }
      let(:b_class_scope) { children(b_class, :body).fetch(0) }
      let(:y_method3) { children(b_class_scope, :body).fetch(0) }
      let(:y_method3_scope) { children(y_method3, :body).fetch(0) }
      let(:super_node) { children(y_method3_scope, :body).fetch(0) }
      let(:block_node) { children(super_node, :block).fetch(0) }
      let(:y_method4) { children(a_class_scope, :body).fetch(2) }
      let(:y_method4_scope) { children(y_method4, :body).fetch(0) }
      let(:return_value5) { children(y_method4_scope, :variables).fetch(1) }
      let(:return_value6) { children(y_method4_scope, :variables).fetch(2) }
      let(:write_e) { statements.fetch(8) }
      let(:y_call) { children(write_e, :value).fetch(0) }
      let(:block_node2) { children(y_call, :block).fetch(0) }
      let(:y_method5) { children(a_class_scope, :body).fetch(3) }
      let(:y_method5_scope) { children(y_method5, :body).fetch(0) }
      let(:return_value7) { children(y_method5_scope, :variables).fetch(1) }
      let(:return_value8) { children(y_method5_scope, :variables).fetch(2) }
      let(:e_class) { statements.fetch(6) }
      let(:e_class_scope) { children(e_class, :body).fetch(0) }
      let(:y_method6) { children(e_class_scope, :body).fetch(0) }
      let(:y_method6_scope) { children(y_method6, :body).fetch(0) }
      let(:super_node2) { children(y_method6_scope, :body).fetch(0) }
      let(:block_node3) { children(super_node2, :block).fetch(0) }
      let(:return_value9) { children(y_method3_scope, :variables).fetch(1) }
      let(:self_definition3) { children(b_class_scope, :variables).fetch(0) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value10) { children(block_scope, :variables).fetch(1) }
      let(:x_definition) { children(block_scope, :variables).fetch(0) }
      let(:c_class) { statements.fetch(4) }
      let(:c_class_scope) { children(c_class, :body).fetch(0) }
      let(:y_method7) { children(c_class_scope, :body).fetch(0) }
      let(:y_method7_scope) { children(y_method7, :body).fetch(0) }
      let(:return_value11) { children(y_method7_scope, :variables).fetch(2) }
      let(:self_definition4) { children(c_class_scope, :variables).fetch(0) }
      let(:b_definition) { children(y_method7_scope, :variables).fetch(1) }
      let(:d_class) { statements.fetch(5) }
      let(:d_class_scope) { children(d_class, :body).fetch(0) }
      let(:y_method8) { children(d_class_scope, :body).fetch(0) }
      let(:y_method8_scope) { children(y_method8, :body).fetch(0) }
      let(:return_value12) { children(y_method8_scope, :variables).fetch(1) }
      let(:self_definition5) { children(d_class_scope, :variables).fetch(0) }
      let(:return_value13) { children(y_method6_scope, :variables).fetch(1) }
      let(:self_definition6) { children(e_class_scope, :variables).fetch(0) }
      let(:block_node3_scope) { children(block_node3, :body).fetch(0) }
      let(:return_value14) { children(block_node3_scope, :variables).fetch(1) }
      let(:x_definition2) { children(block_node3_scope, :variables).fetch(0) }
      let(:d_definition) { variable_definitions.fetch(1) }
      let(:e_definition) { variable_definitions.fetch(2) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value15) { children(block_node2_scope, :variables).fetch(1) }
      let(:x_definition3) { children(block_node2_scope, :variables).fetch(0) }
      let(:f_definition) { variable_definitions.fetch(3) }
      let(:write_f) { statements.fetch(9) }
      let(:y_call2) { children(write_f, :value).fetch(0) }
      let(:block_node4) { children(y_call2, :block).fetch(0) }
      let(:block_node4_scope) { children(block_node4, :body).fetch(0) }
      let(:return_value16) { children(block_node4_scope, :variables).fetch(1) }
      let(:x_definition4) { children(block_node4_scope, :variables).fetch(0) }
      let(:g_definition) { variable_definitions.fetch(4) }
      let(:write_d) { statements.fetch(7) }
      let(:write_g) { statements.fetch(10) }
      let(:constant_read_node) { children(a_class, :constant_path).fetch(0) }
      let(:local_variable_read_node) { children(y_method, :receiver).fetch(0) }
      let(:parameter_node) { children(y_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(y_method_scope, :variables).fetch(0) }
      let(:yield_node) { children(y_method_scope, :body).fetch(0) }
      let(:argument_node) { children(yield_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:local_variable_read_node2) { children(y_method2, :receiver).fetch(0) }
      let(:parameter_node2) { children(y_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node2) { children(y_method2_scope, :variables).fetch(0) }
      let(:yield_node2) { children(y_method2_scope, :body).fetch(0) }
      let(:argument_node2) { children(yield_node2, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_read_node3) { children(y_method4, :receiver).fetch(0) }
      let(:parameter_node3) { children(y_method4, :block_parameter).fetch(0) }
      let(:variable_definition_node3) { children(y_method4_scope, :variables).fetch(0) }
      let(:yield_node3) { children(y_method4_scope, :body).fetch(0) }
      let(:argument_node3) { children(yield_node3, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node3, :value).fetch(0) }
      let(:local_variable_read_node4) { children(y_method5, :receiver).fetch(0) }
      let(:parameter_node4) { children(y_method5, :block_parameter).fetch(0) }
      let(:variable_definition_node4) { children(y_method5_scope, :variables).fetch(0) }
      let(:yield_node4) { children(y_method5_scope, :body).fetch(0) }
      let(:argument_node4) { children(yield_node4, :arguments).fetch(0) }
      let(:integer_node4) { children(argument_node4, :value).fetch(0) }
      let(:constant_read_node2) { children(b_class, :constant_path).fetch(0) }
      let(:local_variable_read_node5) { children(y_method3, :receiver).fetch(0) }
      let(:variable_definition_node5) { children(y_method3_scope, :variables).fetch(0) }
      let(:parameter_node5) { children(block_node, :positional_parameters).fetch(0) }
      let(:float_node) { children(block_scope, :body).fetch(0) }
      let(:constant_read_node3) { children(c_class, :constant_path).fetch(0) }
      let(:local_variable_read_node6) { children(y_method7, :receiver).fetch(0) }
      let(:parameter_node6) { children(y_method7, :block_parameter).fetch(0) }
      let(:variable_definition_node6) { children(y_method7_scope, :variables).fetch(0) }
      let(:super_node3) { children(y_method7_scope, :body).fetch(0) }
      let(:block_argument_node) { children(super_node3, :block).fetch(0) }
      let(:local_variable_read_node7) { children(block_argument_node, :expression).fetch(0) }
      let(:constant_read_node4) { children(d_class, :constant_path).fetch(0) }
      let(:local_variable_read_node8) { children(y_method8, :receiver).fetch(0) }
      let(:variable_definition_node7) { children(y_method8_scope, :variables).fetch(0) }
      let(:super_node4) { children(y_method8_scope, :body).fetch(0) }
      let(:block_argument_node2) { children(super_node4, :block).fetch(0) }
      let(:nil_node) { children(block_argument_node2, :expression).fetch(0) }
      let(:constant_read_node5) { children(e_class, :constant_path).fetch(0) }
      let(:local_variable_read_node9) { children(y_method6, :receiver).fetch(0) }
      let(:variable_definition_node8) { children(y_method6_scope, :variables).fetch(0) }
      let(:parameter_node7) { children(block_node3, :positional_parameters).fetch(0) }
      let(:break_node) { children(block_node3_scope, :body).fetch(0) }
      let(:float_node2) { children(break_node, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_d, :target).fetch(0) }
      let(:call_node) { children(write_d, :value).fetch(0) }
      let(:constant_read_node6) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_target_node2) { children(write_e, :target).fetch(0) }
      let(:constant_read_node7) { children(y_call, :receiver).fetch(0) }
      let(:parameter_node8) { children(block_node2, :positional_parameters).fetch(0) }
      let(:local_variable_read_node10) { children(block_node2_scope, :body).fetch(0) }
      let(:local_variable_target_node3) { children(write_f, :target).fetch(0) }
      let(:constant_read_node8) { children(y_call2, :receiver).fetch(0) }
      let(:parameter_node9) { children(block_node4, :positional_parameters).fetch(0) }
      let(:local_variable_read_node11) { children(block_node4_scope, :body).fetch(0) }
      let(:local_variable_target_node4) { children(write_g, :target).fetch(0) }
      let(:call_node2) { children(write_g, :value).fetch(0) }
      let(:constant_read_node9) { children(call_node2, :receiver).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(5)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(d_definition[:kind]).to eq(:variable_definition)
        expect(d_definition[:line]).to be_nil
        expect(d_definition[:fields].compact.size).to eq(2)
        expect(d_definition[:fields].fetch(:name)).to eq(:d)
        expect(d_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(d_definition)).to be_empty

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(e_definition)).to be_empty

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
        expect(g_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(g_definition)).to be_empty
        expect(statements.drop(2).size).to eq(9)

        expect(a_class[:kind]).to eq(:class)
        expect(a_class[:line]).to eql(5)
        expect(a_class[:fields].compact.size).to eq(1)
        expect(a_class[:fields].fetch(:ancestors)).to eq(%i[A Object BasicObject])
        expect(populated_blocks(a_class).keys).to contain_exactly(:constant_path, :body)
        expect(a_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(a_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(a_class, :body).size).to eq(1)

        expect(a_class_scope[:kind]).to eq(:scope)
        expect(a_class_scope[:line]).to eql(5)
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
        expect(children(a_class_scope, :body).size).to eq(4)

        expect(y_method[:kind]).to eq(:method_definition)
        expect(y_method[:line]).to eql(6)
        expect(y_method[:fields].compact.size).to eq(4)
        expect(y_method[:fields].fetch(:name)).to eq(:y)
        expect(y_method[:fields].fetch(:kind)).to eq(:def)
        expect(y_method[:fields].fetch(:forwarding)).to be(false)
        expect(y_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(y_method).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(y_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_method, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(y_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(children(y_method, :body).size).to eq(1)

        expect(y_method_scope[:kind]).to eq(:scope)
        expect(y_method_scope[:line]).to eql(6)
        expect(y_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(y_method_scope).keys).to contain_exactly(:variables, :body)
        expect(y_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:D>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value2)).to be_empty
        expect(y_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method_scope, :body).size).to eq(1)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(6)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value2.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to be_empty
        expect(yield_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(yield_node).keys).to contain_exactly(:arguments)
        expect(yield_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(6)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(y_method2[:kind]).to eq(:method_definition)
        expect(y_method2[:line]).to eql(6)
        expect(y_method2[:fields].compact.size).to eq(4)
        expect(y_method2[:fields].fetch(:name)).to eq(:y)
        expect(y_method2[:fields].fetch(:kind)).to eq(:def)
        expect(y_method2[:fields].fetch(:forwarding)).to be(false)
        expect(y_method2[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(y_method2).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(y_method2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_method2, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(6)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(y_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y_method2, :block_parameter).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to be_nil
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(children(y_method2, :body).size).to eq(1)

        expect(y_method2_scope[:kind]).to eq(:scope)
        expect(y_method2_scope[:line]).to eql(6)
        expect(y_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(y_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(y_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value3)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Float]")
        expect(populated_blocks(return_value4)).to be_empty
        expect(y_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method2_scope, :body).size).to eq(1)

        expect(yield_node2[:kind]).to eq(:yield)
        expect(yield_node2[:line]).to eql(6)
        expect(yield_node2[:fields].compact.size).to eq(3)
        expect(yield_node2[:fields].fetch(:block_parameter)).to eql(return_value4.fetch(:id))
        expect(yield_node2[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(yield_node2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(yield_node2).keys).to contain_exactly(:arguments)
        expect(yield_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(6)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(6)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(y_method4[:kind]).to eq(:method_definition)
        expect(y_method4[:line]).to eql(6)
        expect(y_method4[:fields].compact.size).to eq(4)
        expect(y_method4[:fields].fetch(:name)).to eq(:y)
        expect(y_method4[:fields].fetch(:kind)).to eq(:def)
        expect(y_method4[:fields].fetch(:forwarding)).to be(false)
        expect(y_method4[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(y_method4).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(y_method4[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_method4, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(6)
        expect(local_variable_read_node3[:fields].compact.size).to eq(1)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(y_method4[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y_method4, :block_parameter).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to be_nil
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(children(y_method4, :body).size).to eq(1)

        expect(y_method4_scope[:kind]).to eq(:scope)
        expect(y_method4_scope[:line]).to eql(6)
        expect(y_method4_scope[:fields].compact).to be_empty
        expect(populated_blocks(y_method4_scope).keys).to contain_exactly(:variables, :body)
        expect(y_method4_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y_method4_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:C>")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value5)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(return_value6)).to be_empty
        expect(y_method4_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method4_scope, :body).size).to eq(1)

        expect(yield_node3[:kind]).to eq(:yield)
        expect(yield_node3[:line]).to eql(6)
        expect(yield_node3[:fields].compact.size).to eq(3)
        expect(yield_node3[:fields].fetch(:block_parameter)).to eql(return_value6.fetch(:id))
        expect(yield_node3[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(yield_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(yield_node3).keys).to contain_exactly(:arguments)
        expect(yield_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node3, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(6)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(6)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(y_method5[:kind]).to eq(:method_definition)
        expect(y_method5[:line]).to eql(6)
        expect(y_method5[:fields].compact.size).to eq(4)
        expect(y_method5[:fields].fetch(:name)).to eq(:y)
        expect(y_method5[:fields].fetch(:kind)).to eq(:def)
        expect(y_method5[:fields].fetch(:forwarding)).to be(false)
        expect(y_method5[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(y_method5).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(y_method5[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_method5, :receiver).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(6)
        expect(local_variable_read_node4[:fields].compact.size).to eq(1)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(y_method5[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y_method5, :block_parameter).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to be_nil
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(children(y_method5, :body).size).to eq(1)

        expect(y_method5_scope[:kind]).to eq(:scope)
        expect(y_method5_scope[:line]).to eql(6)
        expect(y_method5_scope[:fields].compact).to be_empty
        expect(populated_blocks(y_method5_scope).keys).to contain_exactly(:variables, :body)
        expect(y_method5_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y_method5_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:E>")
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value7)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> never]")
        expect(populated_blocks(return_value8)).to be_empty
        expect(y_method5_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method5_scope, :body).size).to eq(1)

        expect(yield_node4[:kind]).to eq(:yield)
        expect(yield_node4[:line]).to eql(6)
        expect(yield_node4[:fields].compact.size).to eq(3)
        expect(yield_node4[:fields].fetch(:block_parameter)).to eql(return_value8.fetch(:id))
        expect(yield_node4[:fields].fetch(:callees)).to match([eql(block_node3.fetch(:id))])
        expect(yield_node4[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(yield_node4).keys).to contain_exactly(:arguments)
        expect(yield_node4[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node4, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(6)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(6)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(b_class[:kind]).to eq(:class)
        expect(b_class[:line]).to eql(8)
        expect(b_class[:fields].compact.size).to eq(1)
        expect(b_class[:fields].fetch(:ancestors)).to eq(%i[B A Object BasicObject])
        expect(populated_blocks(b_class).keys).to contain_exactly(:constant_path, :body)
        expect(b_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(b_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(8)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(b_class, :body).size).to eq(1)

        expect(b_class_scope[:kind]).to eq(:scope)
        expect(b_class_scope[:line]).to eql(8)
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
        expect(children(b_class_scope, :body).size).to eq(1)

        expect(y_method3[:kind]).to eq(:method_definition)
        expect(y_method3[:line]).to eql(9)
        expect(y_method3[:fields].compact.size).to eq(4)
        expect(y_method3[:fields].fetch(:name)).to eq(:y)
        expect(y_method3[:fields].fetch(:kind)).to eq(:def)
        expect(y_method3[:fields].fetch(:forwarding)).to be(false)
        expect(y_method3[:fields].fetch(:return_variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(y_method3).keys).to contain_exactly(:receiver, :body)
        expect(y_method3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_method3, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(9)
        expect(local_variable_read_node5[:fields].compact.size).to eq(1)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(children(y_method3, :body).size).to eq(1)

        expect(y_method3_scope[:kind]).to eq(:scope)
        expect(y_method3_scope[:line]).to eql(9)
        expect(y_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(y_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(y_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y_method3_scope, :variables).size).to eq(2)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact.size).to eq(1)
        expect(return_value9[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value9)).to be_empty
        expect(children(y_method3_scope, :body).size).to eq(1)

        expect(super_node[:kind]).to eq(:super)
        expect(super_node[:line]).to eql(9)
        expect(super_node[:fields].compact.size).to eq(3)
        expect(super_node[:fields].fetch(:forwarding)).to be(false)
        expect(super_node[:fields].fetch(:callee)).to eql(y_method2.fetch(:id))
        expect(super_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(super_node).keys).to contain_exactly(:block)
        expect(super_node[:blocks][:block][:reachable]).to be_nil
        expect(children(super_node, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(9)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(9)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(9)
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
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(9)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(c_class[:kind]).to eq(:class)
        expect(c_class[:line]).to eql(11)
        expect(c_class[:fields].compact.size).to eq(1)
        expect(c_class[:fields].fetch(:ancestors)).to eq(%i[C A Object BasicObject])
        expect(populated_blocks(c_class).keys).to contain_exactly(:constant_path, :body)
        expect(c_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(c_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(11)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:C)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(children(c_class, :body).size).to eq(1)

        expect(c_class_scope[:kind]).to eq(:scope)
        expect(c_class_scope[:line]).to eql(11)
        expect(c_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(c_class_scope).keys).to contain_exactly(:variables, :body)
        expect(c_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(c_class_scope, :variables).size).to eq(1)

        expect(self_definition4[:kind]).to eq(:variable_definition)
        expect(self_definition4[:line]).to be_nil
        expect(self_definition4[:fields].compact.size).to eq(2)
        expect(self_definition4[:fields].fetch(:name)).to eq(:self)
        expect(self_definition4[:fields].fetch(:type)).to eq(:"#<Class:C>")
        expect(populated_blocks(self_definition4)).to be_empty
        expect(children(c_class_scope, :body).size).to eq(1)

        expect(y_method7[:kind]).to eq(:method_definition)
        expect(y_method7[:line]).to eql(12)
        expect(y_method7[:fields].compact.size).to eq(4)
        expect(y_method7[:fields].fetch(:name)).to eq(:y)
        expect(y_method7[:fields].fetch(:kind)).to eq(:def)
        expect(y_method7[:fields].fetch(:forwarding)).to be(false)
        expect(y_method7[:fields].fetch(:return_variable)).to eql(return_value11.fetch(:id))
        expect(populated_blocks(y_method7).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(y_method7[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_method7, :receiver).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(12)
        expect(local_variable_read_node6[:fields].compact.size).to eq(1)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(self_definition4.fetch(:id))
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(y_method7[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(y_method7, :block_parameter).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to eql(12)
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(children(y_method7, :body).size).to eq(1)

        expect(y_method7_scope[:kind]).to eq(:scope)
        expect(y_method7_scope[:line]).to eql(12)
        expect(y_method7_scope[:fields].compact).to be_empty
        expect(populated_blocks(y_method7_scope).keys).to contain_exactly(:variables, :body)
        expect(y_method7_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y_method7_scope, :variables).size).to eq(3)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:C>")
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(b_definition)).to be_empty

        expect(return_value11[:kind]).to eq(:variable_definition)
        expect(return_value11[:line]).to be_nil
        expect(return_value11[:fields].compact.size).to eq(1)
        expect(return_value11[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value11)).to be_empty
        expect(children(y_method7_scope, :body).size).to eq(1)

        expect(super_node3[:kind]).to eq(:super)
        expect(super_node3[:line]).to eql(12)
        expect(super_node3[:fields].compact.size).to eq(3)
        expect(super_node3[:fields].fetch(:forwarding)).to be(false)
        expect(super_node3[:fields].fetch(:callee)).to eql(y_method4.fetch(:id))
        expect(super_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(super_node3).keys).to contain_exactly(:block)
        expect(super_node3[:blocks][:block][:reachable]).to be_nil
        expect(children(super_node3, :block).size).to eq(1)

        expect(block_argument_node[:kind]).to eq(:block_argument)
        expect(block_argument_node[:line]).to eql(12)
        expect(block_argument_node[:fields].compact).to be_empty
        expect(populated_blocks(block_argument_node).keys).to contain_exactly(:expression)
        expect(block_argument_node[:blocks][:expression][:reachable]).to be_nil
        expect(children(block_argument_node, :expression).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(12)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(local_variable_read_node7)).to be_empty

        expect(d_class[:kind]).to eq(:class)
        expect(d_class[:line]).to eql(14)
        expect(d_class[:fields].compact.size).to eq(1)
        expect(d_class[:fields].fetch(:ancestors)).to eq(%i[D A Object BasicObject])
        expect(populated_blocks(d_class).keys).to contain_exactly(:constant_path, :body)
        expect(d_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(d_class, :constant_path).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(14)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:D)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(children(d_class, :body).size).to eq(1)

        expect(d_class_scope[:kind]).to eq(:scope)
        expect(d_class_scope[:line]).to eql(14)
        expect(d_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(d_class_scope).keys).to contain_exactly(:variables, :body)
        expect(d_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(d_class_scope, :variables).size).to eq(1)

        expect(self_definition5[:kind]).to eq(:variable_definition)
        expect(self_definition5[:line]).to be_nil
        expect(self_definition5[:fields].compact.size).to eq(2)
        expect(self_definition5[:fields].fetch(:name)).to eq(:self)
        expect(self_definition5[:fields].fetch(:type)).to eq(:"#<Class:D>")
        expect(populated_blocks(self_definition5)).to be_empty
        expect(children(d_class_scope, :body).size).to eq(1)

        expect(y_method8[:kind]).to eq(:method_definition)
        expect(y_method8[:line]).to eql(15)
        expect(y_method8[:fields].compact.size).to eq(4)
        expect(y_method8[:fields].fetch(:name)).to eq(:y)
        expect(y_method8[:fields].fetch(:kind)).to eq(:def)
        expect(y_method8[:fields].fetch(:forwarding)).to be(false)
        expect(y_method8[:fields].fetch(:return_variable)).to eql(return_value12.fetch(:id))
        expect(populated_blocks(y_method8).keys).to contain_exactly(:receiver, :body)
        expect(y_method8[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_method8, :receiver).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(15)
        expect(local_variable_read_node8[:fields].compact.size).to eq(1)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(self_definition5.fetch(:id))
        expect(populated_blocks(local_variable_read_node8)).to be_empty
        expect(children(y_method8, :body).size).to eq(1)

        expect(y_method8_scope[:kind]).to eq(:scope)
        expect(y_method8_scope[:line]).to eql(15)
        expect(y_method8_scope[:fields].compact).to be_empty
        expect(populated_blocks(y_method8_scope).keys).to contain_exactly(:variables, :body)
        expect(y_method8_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y_method8_scope, :variables).size).to eq(2)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"#<Class:D>")
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(return_value12[:kind]).to eq(:variable_definition)
        expect(return_value12[:line]).to be_nil
        expect(return_value12[:fields].compact.size).to eq(1)
        expect(return_value12[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value12)).to be_empty
        expect(y_method8_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(y_method8_scope, :body).size).to eq(1)

        expect(super_node4[:kind]).to eq(:super)
        expect(super_node4[:line]).to eql(15)
        expect(super_node4[:fields].compact.size).to eq(3)
        expect(super_node4[:fields].fetch(:forwarding)).to be(false)
        expect(super_node4[:fields].fetch(:callee)).to eql(y_method.fetch(:id))
        expect(super_node4[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(super_node4).keys).to contain_exactly(:block)
        expect(super_node4[:blocks][:block][:reachable]).to be_nil
        expect(children(super_node4, :block).size).to eq(1)

        expect(block_argument_node2[:kind]).to eq(:block_argument)
        expect(block_argument_node2[:line]).to eql(15)
        expect(block_argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(block_argument_node2).keys).to contain_exactly(:expression)
        expect(block_argument_node2[:blocks][:expression][:reachable]).to be_nil
        expect(children(block_argument_node2, :expression).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(15)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(e_class[:kind]).to eq(:class)
        expect(e_class[:line]).to eql(17)
        expect(e_class[:fields].compact.size).to eq(1)
        expect(e_class[:fields].fetch(:ancestors)).to eq(%i[E A Object BasicObject])
        expect(populated_blocks(e_class).keys).to contain_exactly(:constant_path, :body)
        expect(e_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(e_class, :constant_path).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(17)
        expect(constant_read_node5[:fields].compact.size).to eq(2)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:E)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node5)).to be_empty
        expect(children(e_class, :body).size).to eq(1)

        expect(e_class_scope[:kind]).to eq(:scope)
        expect(e_class_scope[:line]).to eql(17)
        expect(e_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(e_class_scope).keys).to contain_exactly(:variables, :body)
        expect(e_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(e_class_scope, :variables).size).to eq(1)

        expect(self_definition6[:kind]).to eq(:variable_definition)
        expect(self_definition6[:line]).to be_nil
        expect(self_definition6[:fields].compact.size).to eq(2)
        expect(self_definition6[:fields].fetch(:name)).to eq(:self)
        expect(self_definition6[:fields].fetch(:type)).to eq(:"#<Class:E>")
        expect(populated_blocks(self_definition6)).to be_empty
        expect(children(e_class_scope, :body).size).to eq(1)

        expect(y_method6[:kind]).to eq(:method_definition)
        expect(y_method6[:line]).to eql(18)
        expect(y_method6[:fields].compact.size).to eq(4)
        expect(y_method6[:fields].fetch(:name)).to eq(:y)
        expect(y_method6[:fields].fetch(:kind)).to eq(:def)
        expect(y_method6[:fields].fetch(:forwarding)).to be(false)
        expect(y_method6[:fields].fetch(:return_variable)).to eql(return_value13.fetch(:id))
        expect(populated_blocks(y_method6).keys).to contain_exactly(:receiver, :body)
        expect(y_method6[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_method6, :receiver).size).to eq(1)

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(18)
        expect(local_variable_read_node9[:fields].compact.size).to eq(1)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(self_definition6.fetch(:id))
        expect(populated_blocks(local_variable_read_node9)).to be_empty
        expect(children(y_method6, :body).size).to eq(1)

        expect(y_method6_scope[:kind]).to eq(:scope)
        expect(y_method6_scope[:line]).to eql(18)
        expect(y_method6_scope[:fields].compact).to be_empty
        expect(populated_blocks(y_method6_scope).keys).to contain_exactly(:variables, :body)
        expect(y_method6_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(y_method6_scope, :variables).size).to eq(2)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:"#<Class:E>")
        expect(populated_blocks(variable_definition_node8)).to be_empty

        expect(return_value13[:kind]).to eq(:variable_definition)
        expect(return_value13[:line]).to be_nil
        expect(return_value13[:fields].compact.size).to eq(1)
        expect(return_value13[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value13)).to be_empty
        expect(children(y_method6_scope, :body).size).to eq(1)

        expect(super_node2[:kind]).to eq(:super)
        expect(super_node2[:line]).to eql(18)
        expect(super_node2[:fields].compact.size).to eq(3)
        expect(super_node2[:fields].fetch(:forwarding)).to be(false)
        expect(super_node2[:fields].fetch(:callee)).to eql(y_method5.fetch(:id))
        expect(super_node2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(super_node2).keys).to contain_exactly(:block)
        expect(children(super_node2, :block).size).to eq(1)

        expect(block_node3[:kind]).to eq(:block)
        expect(block_node3[:line]).to eql(18)
        expect(block_node3[:fields].compact.size).to eq(2)
        expect(block_node3[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node3[:fields].fetch(:return_variable)).to eql(return_value14.fetch(:id))
        expect(populated_blocks(block_node3).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node3, :positional_parameters).size).to eq(1)

        expect(parameter_node7[:kind]).to eq(:parameter)
        expect(parameter_node7[:line]).to eql(18)
        expect(parameter_node7[:fields].compact.size).to eq(1)
        expect(parameter_node7[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node7)).to be_empty
        expect(block_node3[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node3, :body).size).to eq(1)

        expect(block_node3_scope[:kind]).to eq(:scope)
        expect(block_node3_scope[:line]).to eql(18)
        expect(block_node3_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node3_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node3_scope, :variables).size).to eq(2)

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(2)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(x_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(return_value14[:kind]).to eq(:variable_definition)
        expect(return_value14[:line]).to be_nil
        expect(return_value14[:fields].compact.size).to eq(1)
        expect(return_value14[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value14)).to be_empty
        expect(block_node3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node3_scope, :body).size).to eq(1)

        expect(break_node[:kind]).to eq(:break)
        expect(break_node[:line]).to eql(18)
        expect(break_node[:fields].compact.size).to eq(1)
        expect(break_node[:fields].fetch(:target)).to eql(block_node3.fetch(:id))
        expect(populated_blocks(break_node).keys).to contain_exactly(:value)
        expect(break_node[:blocks][:value][:reachable]).to be_nil
        expect(children(break_node, :value).size).to eq(1)

        expect(float_node2[:kind]).to eq(:float)
        expect(float_node2[:line]).to eql(18)
        expect(float_node2[:fields].compact.size).to eq(1)
        expect(float_node2[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node2)).to be_empty

        expect(write_d[:kind]).to eq(:write)
        expect(write_d[:line]).to eql(20)
        expect(write_d[:fields].compact).to be_empty
        expect(populated_blocks(write_d).keys).to contain_exactly(:target, :value)
        expect(write_d[:blocks][:target][:reachable]).to be_nil
        expect(children(write_d, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(20)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_d, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(20)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:y)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(y_method3.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(20)
        expect(constant_read_node6[:fields].compact.size).to eq(4)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node6[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(constant_read_node6[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node6)).to be_empty

        expect(write_e[:kind]).to eq(:write)
        expect(write_e[:line]).to eql(21)
        expect(write_e[:fields].compact).to be_empty
        expect(populated_blocks(write_e).keys).to contain_exactly(:target, :value)
        expect(write_e[:blocks][:target][:reachable]).to be_nil
        expect(children(write_e, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(21)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_e, :value).size).to eq(1)

        expect(y_call[:kind]).to eq(:call)
        expect(y_call[:line]).to eql(21)
        expect(y_call[:fields].compact.size).to eq(6)
        expect(y_call[:fields].fetch(:name)).to eq(:y)
        expect(y_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(y_call[:fields].fetch(:forwarding)).to be(false)
        expect(y_call[:fields].fetch(:attribute_write)).to be(false)
        expect(y_call[:fields].fetch(:callee)).to eql(y_method7.fetch(:id))
        expect(y_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(y_call).keys).to contain_exactly(:receiver, :block)
        expect(y_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_call, :receiver).size).to eq(1)

        expect(constant_read_node7[:kind]).to eq(:constant_read)
        expect(constant_read_node7[:line]).to eql(21)
        expect(constant_read_node7[:fields].compact.size).to eq(4)
        expect(constant_read_node7[:fields].fetch(:name)).to eq(:C)
        expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node7[:fields].fetch(:type)).to eq(:"#<Class:C>")
        expect(constant_read_node7[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node7)).to be_empty
        expect(children(y_call, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(21)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value15.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node2, :positional_parameters).size).to eq(1)

        expect(parameter_node8[:kind]).to eq(:parameter)
        expect(parameter_node8[:line]).to eql(21)
        expect(parameter_node8[:fields].compact.size).to eq(1)
        expect(parameter_node8[:fields].fetch(:variable)).to eql(x_definition3.fetch(:id))
        expect(populated_blocks(parameter_node8)).to be_empty
        expect(block_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(21)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(2)

        expect(x_definition3[:kind]).to eq(:variable_definition)
        expect(x_definition3[:line]).to be_nil
        expect(x_definition3[:fields].compact.size).to eq(2)
        expect(x_definition3[:fields].fetch(:name)).to eq(:x)
        expect(x_definition3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition3)).to be_empty

        expect(return_value15[:kind]).to eq(:variable_definition)
        expect(return_value15[:line]).to be_nil
        expect(return_value15[:fields].compact.size).to eq(1)
        expect(return_value15[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value15)).to be_empty
        expect(block_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(local_variable_read_node10[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node10[:line]).to eql(21)
        expect(local_variable_read_node10[:fields].compact.size).to eq(2)
        expect(local_variable_read_node10[:fields].fetch(:variable)).to eql(x_definition3.fetch(:id))
        expect(local_variable_read_node10[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node10)).to be_empty

        expect(write_f[:kind]).to eq(:write)
        expect(write_f[:line]).to eql(22)
        expect(write_f[:fields].compact).to be_empty
        expect(populated_blocks(write_f).keys).to contain_exactly(:target, :value)
        expect(write_f[:blocks][:target][:reachable]).to be_nil
        expect(children(write_f, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(22)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_f, :value).size).to eq(1)

        expect(y_call2[:kind]).to eq(:call)
        expect(y_call2[:line]).to eql(22)
        expect(y_call2[:fields].compact.size).to eq(6)
        expect(y_call2[:fields].fetch(:name)).to eq(:y)
        expect(y_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(y_call2[:fields].fetch(:forwarding)).to be(false)
        expect(y_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(y_call2[:fields].fetch(:callee)).to eql(y_method8.fetch(:id))
        expect(y_call2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(y_call2).keys).to contain_exactly(:receiver, :block)
        expect(y_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_call2, :receiver).size).to eq(1)

        expect(constant_read_node8[:kind]).to eq(:constant_read)
        expect(constant_read_node8[:line]).to eql(22)
        expect(constant_read_node8[:fields].compact.size).to eq(4)
        expect(constant_read_node8[:fields].fetch(:name)).to eq(:D)
        expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node8[:fields].fetch(:type)).to eq(:"#<Class:D>")
        expect(constant_read_node8[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node8)).to be_empty
        expect(children(y_call2, :block).size).to eq(1)

        expect(block_node4[:kind]).to eq(:block)
        expect(block_node4[:line]).to eql(22)
        expect(block_node4[:fields].compact.size).to eq(2)
        expect(block_node4[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node4[:fields].fetch(:return_variable)).to eql(return_value16.fetch(:id))
        expect(populated_blocks(block_node4).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node4[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node4, :positional_parameters).size).to eq(1)

        expect(parameter_node9[:kind]).to eq(:parameter)
        expect(parameter_node9[:line]).to eql(22)
        expect(parameter_node9[:fields].compact.size).to eq(1)
        expect(parameter_node9[:fields].fetch(:variable)).to eql(x_definition4.fetch(:id))
        expect(populated_blocks(parameter_node9)).to be_empty
        expect(block_node4[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node4, :body).size).to eq(1)

        expect(block_node4_scope[:kind]).to eq(:scope)
        expect(block_node4_scope[:line]).to eql(22)
        expect(block_node4_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node4_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node4_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node4_scope, :variables).size).to eq(2)

        expect(x_definition4[:kind]).to eq(:variable_definition)
        expect(x_definition4[:line]).to be_nil
        expect(x_definition4[:fields].compact.size).to eq(1)
        expect(x_definition4[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition4)).to be_empty

        expect(return_value16[:kind]).to eq(:variable_definition)
        expect(return_value16[:line]).to be_nil
        expect(return_value16[:fields].compact).to be_empty
        expect(populated_blocks(return_value16)).to be_empty
        expect(block_node4_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node4_scope, :body).size).to eq(1)

        expect(local_variable_read_node11[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node11[:line]).to eql(22)
        expect(local_variable_read_node11[:fields].compact.size).to eq(1)
        expect(local_variable_read_node11[:fields].fetch(:variable)).to eql(x_definition4.fetch(:id))
        expect(populated_blocks(local_variable_read_node11)).to be_empty

        expect(write_g[:kind]).to eq(:write)
        expect(write_g[:line]).to eql(23)
        expect(write_g[:fields].compact).to be_empty
        expect(populated_blocks(write_g).keys).to contain_exactly(:target, :value)
        expect(write_g[:blocks][:target][:reachable]).to be_nil
        expect(children(write_g, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(23)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(g_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_g, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(23)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:y)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(y_method6.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(constant_read_node9[:kind]).to eq(:constant_read)
        expect(constant_read_node9[:line]).to eql(23)
        expect(constant_read_node9[:fields].compact.size).to eq(4)
        expect(constant_read_node9[:fields].fetch(:name)).to eq(:E)
        expect(constant_read_node9[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node9[:fields].fetch(:type)).to eq(:"#<Class:E>")
        expect(constant_read_node9[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node9)).to be_empty
      end
    end

    context "with super with a block literal to a method that keeps the block in a named parameter" do
      let(:source) { <<~RUBY }
        #{prelude}class P
          def self.k(&f) = f
        end
        class Q < P
          def self.k
            v = 1
            super { v }
            v = nil
          end
        end
        h = Q.k
      RUBY

      let(:p_class) { statements.fetch(2) }
      let(:p_class_scope) { children(p_class, :body).fetch(0) }
      let(:k_method) { children(p_class_scope, :body).fetch(0) }
      let(:k_method_scope) { children(k_method, :body).fetch(0) }
      let(:return_value) { children(k_method_scope, :variables).fetch(2) }
      let(:self_definition2) { children(p_class_scope, :variables).fetch(0) }
      let(:f_definition) { children(k_method_scope, :variables).fetch(1) }
      let(:q_class) { statements.fetch(3) }
      let(:q_class_scope) { children(q_class, :body).fetch(0) }
      let(:k_method2) { children(q_class_scope, :body).fetch(0) }
      let(:k_method2_scope) { children(k_method2, :body).fetch(0) }
      let(:return_value2) { children(k_method2_scope, :variables).fetch(2) }
      let(:self_definition3) { children(q_class_scope, :variables).fetch(0) }
      let(:v_definition) { children(k_method2_scope, :variables).fetch(1) }
      let(:super_node) { children(k_method2_scope, :body).fetch(1) }
      let(:block_node) { children(super_node, :block).fetch(0) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value3) { children(block_scope, :variables).fetch(0) }
      let(:h_definition) { variable_definitions.fetch(1) }
      let(:write_v) { children(k_method2_scope, :body).fetch(0) }
      let(:write_v2) { children(k_method2_scope, :body).fetch(2) }
      let(:write_h) { statements.fetch(4) }
      let(:constant_read_node) { children(p_class, :constant_path).fetch(0) }
      let(:local_variable_read_node) { children(k_method, :receiver).fetch(0) }
      let(:parameter_node) { children(k_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(k_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(k_method_scope, :body).fetch(0) }
      let(:constant_read_node2) { children(q_class, :constant_path).fetch(0) }
      let(:local_variable_read_node3) { children(k_method2, :receiver).fetch(0) }
      let(:variable_definition_node2) { children(k_method2_scope, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_v, :target).fetch(0) }
      let(:integer_node) { children(write_v, :value).fetch(0) }
      let(:local_variable_read_node4) { children(block_scope, :body).fetch(0) }
      let(:local_variable_target_node2) { children(write_v2, :target).fetch(0) }
      let(:nil_node) { children(write_v2, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_h, :target).fetch(0) }
      let(:call_node) { children(write_h, :value).fetch(0) }
      let(:constant_read_node3) { children(call_node, :receiver).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(h_definition[:kind]).to eq(:variable_definition)
        expect(h_definition[:line]).to be_nil
        expect(h_definition[:fields].compact.size).to eq(2)
        expect(h_definition[:fields].fetch(:name)).to eq(:h)
        expect(h_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(h_definition)).to be_empty
        expect(statements.drop(2).size).to eq(3)

        expect(p_class[:kind]).to eq(:class)
        expect(p_class[:line]).to eql(5)
        expect(p_class[:fields].compact.size).to eq(1)
        expect(p_class[:fields].fetch(:ancestors)).to eq(%i[P Object BasicObject])
        expect(populated_blocks(p_class).keys).to contain_exactly(:constant_path, :body)
        expect(p_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(p_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:P)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(p_class, :body).size).to eq(1)

        expect(p_class_scope[:kind]).to eq(:scope)
        expect(p_class_scope[:line]).to eql(5)
        expect(p_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(p_class_scope).keys).to contain_exactly(:variables, :body)
        expect(p_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(p_class_scope, :variables).size).to eq(1)

        expect(self_definition2[:kind]).to eq(:variable_definition)
        expect(self_definition2[:line]).to be_nil
        expect(self_definition2[:fields].compact.size).to eq(2)
        expect(self_definition2[:fields].fetch(:name)).to eq(:self)
        expect(self_definition2[:fields].fetch(:type)).to eq(:"#<Class:P>")
        expect(populated_blocks(self_definition2)).to be_empty
        expect(children(p_class_scope, :body).size).to eq(1)

        expect(k_method[:kind]).to eq(:method_definition)
        expect(k_method[:line]).to eql(6)
        expect(k_method[:fields].compact.size).to eq(4)
        expect(k_method[:fields].fetch(:name)).to eq(:k)
        expect(k_method[:fields].fetch(:kind)).to eq(:def)
        expect(k_method[:fields].fetch(:forwarding)).to be(false)
        expect(k_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(k_method).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(k_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(k_method, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(k_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(k_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(children(k_method, :body).size).to eq(1)

        expect(k_method_scope[:kind]).to eq(:scope)
        expect(k_method_scope[:line]).to eql(6)
        expect(k_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(k_method_scope).keys).to contain_exactly(:variables, :body)
        expect(k_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(k_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Q>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(f_definition[:kind]).to eq(:variable_definition)
        expect(f_definition[:line]).to be_nil
        expect(f_definition[:fields].compact.size).to eq(2)
        expect(f_definition[:fields].fetch(:name)).to eq(:f)
        expect(f_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(populated_blocks(f_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(populated_blocks(return_value)).to be_empty
        expect(k_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(k_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(6)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(q_class[:kind]).to eq(:class)
        expect(q_class[:line]).to eql(8)
        expect(q_class[:fields].compact.size).to eq(1)
        expect(q_class[:fields].fetch(:ancestors)).to eq(%i[Q P Object BasicObject])
        expect(populated_blocks(q_class).keys).to contain_exactly(:constant_path, :body)
        expect(q_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(q_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(8)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Q)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(q_class, :body).size).to eq(1)

        expect(q_class_scope[:kind]).to eq(:scope)
        expect(q_class_scope[:line]).to eql(8)
        expect(q_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(q_class_scope).keys).to contain_exactly(:variables, :body)
        expect(q_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(q_class_scope, :variables).size).to eq(1)

        expect(self_definition3[:kind]).to eq(:variable_definition)
        expect(self_definition3[:line]).to be_nil
        expect(self_definition3[:fields].compact.size).to eq(2)
        expect(self_definition3[:fields].fetch(:name)).to eq(:self)
        expect(self_definition3[:fields].fetch(:type)).to eq(:"#<Class:Q>")
        expect(populated_blocks(self_definition3)).to be_empty
        expect(children(q_class_scope, :body).size).to eq(1)

        expect(k_method2[:kind]).to eq(:method_definition)
        expect(k_method2[:line]).to eql(9)
        expect(k_method2[:fields].compact.size).to eq(4)
        expect(k_method2[:fields].fetch(:name)).to eq(:k)
        expect(k_method2[:fields].fetch(:kind)).to eq(:def)
        expect(k_method2[:fields].fetch(:forwarding)).to be(false)
        expect(k_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(k_method2).keys).to contain_exactly(:receiver, :body)
        expect(k_method2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(k_method2, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(9)
        expect(local_variable_read_node3[:fields].compact.size).to eq(1)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(children(k_method2, :body).size).to eq(1)

        expect(k_method2_scope[:kind]).to eq(:scope)
        expect(k_method2_scope[:line]).to eql(9)
        expect(k_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(k_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(k_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(k_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:Q>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(v_definition)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value2)).to be_empty
        expect(children(k_method2_scope, :body).size).to eq(3)

        expect(write_v[:kind]).to eq(:write)
        expect(write_v[:line]).to eql(10)
        expect(write_v[:fields].compact).to be_empty
        expect(populated_blocks(write_v).keys).to contain_exactly(:target, :value)
        expect(write_v[:blocks][:target][:reachable]).to be_nil
        expect(children(write_v, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(10)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_v[:blocks][:value][:reachable]).to be_nil
        expect(children(write_v, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(10)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(super_node[:kind]).to eq(:super)
        expect(super_node[:line]).to eql(11)
        expect(super_node[:fields].compact.size).to eq(3)
        expect(super_node[:fields].fetch(:forwarding)).to be(false)
        expect(super_node[:fields].fetch(:callee)).to eql(k_method.fetch(:id))
        expect(super_node[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(populated_blocks(super_node).keys).to contain_exactly(:block)
        expect(super_node[:blocks][:block][:reachable]).to be_nil
        expect(children(super_node, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(11)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:body)
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(11)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(1)

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value3)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(11)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(write_v2[:kind]).to eq(:write)
        expect(write_v2[:line]).to eql(12)
        expect(write_v2[:fields].compact).to be_empty
        expect(populated_blocks(write_v2).keys).to contain_exactly(:target, :value)
        expect(write_v2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_v2, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(12)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_v2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_v2, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(12)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_h[:kind]).to eq(:write)
        expect(write_h[:line]).to eql(15)
        expect(write_h[:fields].compact).to be_empty
        expect(populated_blocks(write_h).keys).to contain_exactly(:target, :value)
        expect(write_h[:blocks][:target][:reachable]).to be_nil
        expect(children(write_h, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(15)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(h_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_h, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(15)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:k)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(k_method2.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(15)
        expect(constant_read_node3[:fields].compact.size).to eq(4)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:Q)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node3[:fields].fetch(:type)).to eq(:"#<Class:Q>")
        expect(constant_read_node3[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node3)).to be_empty
      end
    end

    context "with super to lambda with a block literal that returns and without a block" do
      let(:source) { <<~RUBY }
        #{prelude}class Class
        end
        class Object
          Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class I
          def self.lambda = super { |x| return 1 }
        end
        class J
          def self.lambda = super
        end
        l = I.lambda
        n = l.call(3)
        o = l.call(3, 4)
        m = J.lambda { |x| x }
      RUBY

      let(:object_class) { statements.fetch(3) }
      let(:object_class_scope) { children(object_class, :body).fetch(0) }
      let(:lambda_method) { children(object_class_scope, :body).fetch(0) }
      let(:lambda_method_scope) { children(lambda_method, :body).fetch(0) }
      let(:return_value) { children(lambda_method_scope, :variables).fetch(1) }
      let(:proc_class) { statements.fetch(4) }
      let(:proc_class_scope) { children(proc_class, :body).fetch(0) }
      let(:call_method) { children(proc_class_scope, :body).fetch(0) }
      let(:call_method_scope) { children(call_method, :body).fetch(0) }
      let(:return_value2) { children(call_method_scope, :variables).fetch(1) }
      let(:return_value3) { children(call_method_scope, :variables).fetch(3) }
      let(:i_class) { statements.fetch(5) }
      let(:i_class_scope) { children(i_class, :body).fetch(0) }
      let(:lambda_method2) { children(i_class_scope, :body).fetch(0) }
      let(:lambda_method2_scope) { children(lambda_method2, :body).fetch(0) }
      let(:super_node) { children(lambda_method2_scope, :body).fetch(0) }
      let(:block_node) { children(super_node, :block).fetch(0) }
      let(:call_method2) { children(proc_class_scope, :body).fetch(1) }
      let(:call_method2_scope) { children(call_method2, :body).fetch(0) }
      let(:return_value4) { children(call_method2_scope, :variables).fetch(1) }
      let(:return_value5) { children(call_method2_scope, :variables).fetch(3) }
      let(:return_value6) { children(call_method2_scope, :variables).fetch(4) }
      let(:return_value7) { children(lambda_method2_scope, :variables).fetch(1) }
      let(:self_definition2) { children(i_class_scope, :variables).fetch(0) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value8) { children(block_scope, :variables).fetch(1) }
      let(:x_definition) { children(block_scope, :variables).fetch(0) }
      let(:j_class) { statements.fetch(6) }
      let(:j_class_scope) { children(j_class, :body).fetch(0) }
      let(:lambda_method3) { children(j_class_scope, :body).fetch(0) }
      let(:lambda_method3_scope) { children(lambda_method3, :body).fetch(0) }
      let(:return_value9) { children(lambda_method3_scope, :variables).fetch(1) }
      let(:self_definition3) { children(j_class_scope, :variables).fetch(0) }
      let(:return_value10) { children(lambda_method3_scope, :variables).fetch(2) }
      let(:l_definition) { variable_definitions.fetch(1) }
      let(:n_definition) { variable_definitions.fetch(2) }
      let(:o_definition) { variable_definitions.fetch(3) }
      let(:m_definition) { variable_definitions.fetch(4) }
      let(:write_m) { statements.fetch(10) }
      let(:lambda_call) { children(write_m, :value).fetch(0) }
      let(:block_node2) { children(lambda_call, :block).fetch(0) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value11) { children(block_node2_scope, :variables).fetch(1) }
      let(:x_definition2) { children(block_node2_scope, :variables).fetch(0) }
      let(:class_class) { statements.fetch(2) }
      let(:write_l) { statements.fetch(7) }
      let(:write_n) { statements.fetch(8) }
      let(:call_call) { children(write_n, :value).fetch(0) }
      let(:write_o) { statements.fetch(9) }
      let(:call_call2) { children(write_o, :value).fetch(0) }
      let(:constant_read_node) { children(class_class, :constant_path).fetch(0) }
      let(:scope_node) { children(class_class, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node2) { children(object_class, :constant_path).fetch(0) }
      let(:variable_definition_node2) { children(object_class_scope, :variables).fetch(0) }
      let(:variable_definition_node3) { children(lambda_method_scope, :variables).fetch(0) }
      let(:constant_read_node3) { children(proc_class, :constant_path).fetch(0) }
      let(:variable_definition_node4) { children(proc_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(call_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node5) { children(call_method_scope, :variables).fetch(0) }
      let(:proc_call_node) { children(call_method_scope, :body).fetch(0) }
      let(:call_block_parameter) { children(call_method, :block_parameter).fetch(0) }
      let(:call_block_definition) { children(call_method_scope, :variables).fetch(2) }
      let(:call_block_argument) { children(proc_call_node, :block).fetch(0) }
      let(:call_block_read) { children(call_block_argument, :expression).fetch(0) }
      let(:argument_node) { children(proc_call_node, :arguments).fetch(0) }
      let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }
      let(:parameter_node2) { children(call_method2, :positional_parameters).fetch(0) }
      let(:parameter_node3) { children(call_method2, :positional_parameters).fetch(1) }
      let(:variable_definition_node6) { children(call_method2_scope, :variables).fetch(0) }
      let(:proc_call_node2) { children(call_method2_scope, :body).fetch(0) }
      let(:call_method2_block_parameter) { children(call_method2, :block_parameter).fetch(0) }
      let(:call_method2_block_definition) { children(call_method2_scope, :variables).fetch(2) }
      let(:call_method2_block_argument) { children(proc_call_node2, :block).fetch(0) }
      let(:call_method2_block_read) { children(call_method2_block_argument, :expression).fetch(0) }
      let(:argument_node2) { children(proc_call_node2, :arguments).fetch(0) }
      let(:local_variable_read_node2) { children(argument_node2, :value).fetch(0) }
      let(:argument_node3) { children(proc_call_node2, :arguments).fetch(1) }
      let(:local_variable_read_node3) { children(argument_node3, :value).fetch(0) }
      let(:constant_read_node4) { children(i_class, :constant_path).fetch(0) }
      let(:local_variable_read_node4) { children(lambda_method2, :receiver).fetch(0) }
      let(:variable_definition_node7) { children(lambda_method2_scope, :variables).fetch(0) }
      let(:parameter_node4) { children(block_node, :positional_parameters).fetch(0) }
      let(:return_node) { children(block_scope, :body).fetch(0) }
      let(:integer_node) { children(return_node, :value).fetch(0) }
      let(:constant_read_node5) { children(j_class, :constant_path).fetch(0) }
      let(:local_variable_read_node5) { children(lambda_method3, :receiver).fetch(0) }
      let(:parameter_node5) { children(lambda_method3, :block_parameter).fetch(0) }
      let(:variable_definition_node8) { children(lambda_method3_scope, :variables).fetch(0) }
      let(:super_node2) { children(lambda_method3_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_l, :target).fetch(0) }
      let(:call_node) { children(write_l, :value).fetch(0) }
      let(:constant_read_node6) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_target_node2) { children(write_n, :target).fetch(0) }
      let(:local_variable_read_node6) { children(call_call, :receiver).fetch(0) }
      let(:argument_node4) { children(call_call, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node4, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_o, :target).fetch(0) }
      let(:local_variable_read_node7) { children(call_call2, :receiver).fetch(0) }
      let(:argument_node5) { children(call_call2, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node5, :value).fetch(0) }
      let(:argument_node6) { children(call_call2, :arguments).fetch(1) }
      let(:integer_node4) { children(argument_node6, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_m, :target).fetch(0) }
      let(:constant_read_node7) { children(lambda_call, :receiver).fetch(0) }
      let(:parameter_node6) { children(block_node2, :positional_parameters).fetch(0) }
      let(:local_variable_read_node8) { children(block_node2_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(5)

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

        expect(m_definition[:kind]).to eq(:variable_definition)
        expect(m_definition[:line]).to be_nil
        expect(m_definition[:fields].compact.size).to eq(2)
        expect(m_definition[:fields].fetch(:name)).to eq(:m)
        expect(m_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(m_definition)).to be_empty
        expect(statements.drop(2).size).to eq(9)

        expect(class_class[:kind]).to eq(:class)
        expect(class_class[:line]).to eql(5)
        expect(class_class[:fields].compact.size).to eq(2)
        expect(class_class[:fields].fetch(:type)).to eq(:nil)
        expect(class_class[:fields].fetch(:ancestors)).to eq(%i[Class Object BasicObject])
        expect(populated_blocks(class_class).keys).to contain_exactly(:constant_path, :body)
        expect(class_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(class_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Class)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(class_class[:blocks][:body][:reachable]).to be_nil
        expect(children(class_class, :body).size).to eq(1)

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
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Class>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(object_class[:kind]).to eq(:class)
        expect(object_class[:line]).to eql(7)
        expect(object_class[:fields].compact.size).to eq(1)
        expect(object_class[:fields].fetch(:ancestors)).to eq(%i[Object BasicObject])
        expect(populated_blocks(object_class).keys).to contain_exactly(:constant_path, :body)
        expect(object_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(object_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(7)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Object)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(object_class, :body).size).to eq(1)

        expect(object_class_scope[:kind]).to eq(:scope)
        expect(object_class_scope[:line]).to eql(7)
        expect(object_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(object_class_scope).keys).to contain_exactly(:variables, :body)
        expect(object_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(object_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:Object>")
        expect(populated_blocks(variable_definition_node2)).to be_empty
        expect(object_class_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(object_class_scope, :body).size).to eq(1)

        expect(lambda_method[:kind]).to eq(:method_definition)
        expect(lambda_method[:line]).to eql(8)
        expect(lambda_method[:fields].compact.size).to eq(4)
        expect(lambda_method[:fields].fetch(:name)).to eq(:lambda)
        expect(lambda_method[:fields].fetch(:kind)).to eq(:builtin_def)
        expect(lambda_method[:fields].fetch(:forwarding)).to be(false)
        expect(lambda_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(lambda_method).keys).to contain_exactly(:body)
        expect(lambda_method[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_method, :body).size).to eq(1)

        expect(lambda_method_scope[:kind]).to eq(:scope)
        expect(lambda_method_scope[:line]).to eql(8)
        expect(lambda_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(lambda_method_scope).keys).to contain_exactly(:variables)
        expect(lambda_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(lambda_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(1)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Proc)
        expect(populated_blocks(return_value)).to be_empty

        expect(proc_class[:kind]).to eq(:class)
        expect(proc_class[:line]).to eql(10)
        expect(proc_class[:fields].compact.size).to eq(1)
        expect(proc_class[:fields].fetch(:ancestors)).to eq(%i[Proc Object BasicObject])
        expect(populated_blocks(proc_class).keys).to contain_exactly(:constant_path, :body)
        expect(proc_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(proc_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(10)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:Proc)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(children(proc_class, :body).size).to eq(1)

        expect(proc_class_scope[:kind]).to eq(:scope)
        expect(proc_class_scope[:line]).to eql(10)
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
        expect(call_method[:line]).to eql(11)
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
        expect(call_method_scope[:line]).to eql(11)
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
        expect(proc_call_node[:line]).to eql(11)
        expect(proc_call_node[:fields].compact.size).to eq(3)
        expect(proc_call_node[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node[:fields][:callees]).to match([eql(block_node.fetch(:id))])
        expect(proc_call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(proc_call_node).keys).to contain_exactly(:arguments, :block)
        expect(proc_call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(11)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(11)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(proc_call_node[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call_node, :block).size).to eq(1)

        expect(call_block_argument[:kind]).to eq(:block_argument)
        expect(call_block_argument[:line]).to eql(11)
        expect(call_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(call_block_argument).keys).to contain_exactly(:expression)
        expect(call_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(call_block_argument, :expression).size).to eq(1)

        expect(call_block_read[:kind]).to eq(:local_variable_read)
        expect(call_block_read[:line]).to eql(11)
        expect(call_block_read[:fields].compact.size).to eq(2)
        expect(call_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(call_block_read[:fields].fetch(:variable)).to eql(call_block_definition.fetch(:id))
        expect(populated_blocks(call_block_read)).to be_empty

        expect(call_method2[:kind]).to eq(:method_definition)
        expect(call_method2[:line]).to eql(11)
        expect(call_method2[:fields].compact.size).to eq(4)
        expect(call_method2[:fields].fetch(:name)).to eq(:call)
        expect(call_method2[:fields].fetch(:kind)).to eq(:def)
        expect(call_method2[:fields].fetch(:forwarding)).to be(true)
        expect(call_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(call_method2).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(call_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(call_method2, :positional_parameters).size).to eq(2)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to be_nil
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to be_nil
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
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
        expect(call_method2_scope[:line]).to eql(11)
        expect(call_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(call_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(call_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(call_method2_scope, :variables).size).to eq(5)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(variable_definition_node6)).to be_empty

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

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value6)).to be_empty
        expect(children(call_method2_scope, :body).size).to eq(1)

        expect(proc_call_node2[:kind]).to eq(:proc_call)
        expect(proc_call_node2[:line]).to eql(11)
        expect(proc_call_node2[:fields].compact.size).to eq(3)
        expect(proc_call_node2[:fields].fetch(:forwarding)).to be(true)
        expect(proc_call_node2[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(proc_call_node2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(proc_call_node2).keys).to contain_exactly(:arguments, :block)
        expect(proc_call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(proc_call_node2, :arguments).size).to eq(2)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(11)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(11)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(return_value5.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(11)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(11)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(proc_call_node2[:blocks][:block][:reachable]).to be_nil
        expect(children(proc_call_node2, :block).size).to eq(1)

        expect(call_method2_block_argument[:kind]).to eq(:block_argument)
        expect(call_method2_block_argument[:line]).to eql(11)
        expect(call_method2_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(call_method2_block_argument).keys).to contain_exactly(:expression)
        expect(call_method2_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(call_method2_block_argument, :expression).size).to eq(1)

        expect(call_method2_block_read[:kind]).to eq(:local_variable_read)
        expect(call_method2_block_read[:line]).to eql(11)
        expect(call_method2_block_read[:fields].compact.size).to eq(2)
        expect(call_method2_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(call_method2_block_read[:fields].fetch(:variable)).to eql(call_method2_block_definition.fetch(:id))
        expect(populated_blocks(call_method2_block_read)).to be_empty

        expect(i_class[:kind]).to eq(:class)
        expect(i_class[:line]).to eql(13)
        expect(i_class[:fields].compact.size).to eq(1)
        expect(i_class[:fields].fetch(:ancestors)).to eq(%i[I Object BasicObject])
        expect(populated_blocks(i_class).keys).to contain_exactly(:constant_path, :body)
        expect(i_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(i_class, :constant_path).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(13)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:I)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(children(i_class, :body).size).to eq(1)

        expect(i_class_scope[:kind]).to eq(:scope)
        expect(i_class_scope[:line]).to eql(13)
        expect(i_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(i_class_scope).keys).to contain_exactly(:variables, :body)
        expect(i_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(i_class_scope, :variables).size).to eq(1)

        expect(self_definition2[:kind]).to eq(:variable_definition)
        expect(self_definition2[:line]).to be_nil
        expect(self_definition2[:fields].compact.size).to eq(2)
        expect(self_definition2[:fields].fetch(:name)).to eq(:self)
        expect(self_definition2[:fields].fetch(:type)).to eq(:"#<Class:I>")
        expect(populated_blocks(self_definition2)).to be_empty
        expect(children(i_class_scope, :body).size).to eq(1)

        expect(lambda_method2[:kind]).to eq(:method_definition)
        expect(lambda_method2[:line]).to eql(14)
        expect(lambda_method2[:fields].compact.size).to eq(4)
        expect(lambda_method2[:fields].fetch(:name)).to eq(:lambda)
        expect(lambda_method2[:fields].fetch(:kind)).to eq(:def)
        expect(lambda_method2[:fields].fetch(:forwarding)).to be(false)
        expect(lambda_method2[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(lambda_method2).keys).to contain_exactly(:receiver, :body)
        expect(lambda_method2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(lambda_method2, :receiver).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(14)
        expect(local_variable_read_node4[:fields].compact.size).to eq(1)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(children(lambda_method2, :body).size).to eq(1)

        expect(lambda_method2_scope[:kind]).to eq(:scope)
        expect(lambda_method2_scope[:line]).to eql(14)
        expect(lambda_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(lambda_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(lambda_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(lambda_method2_scope, :variables).size).to eq(2)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"#<Class:I>")
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(return_value7)).to be_empty
        expect(children(lambda_method2_scope, :body).size).to eq(1)

        expect(super_node[:kind]).to eq(:super)
        expect(super_node[:line]).to eql(14)
        expect(super_node[:fields].compact.size).to eq(3)
        expect(super_node[:fields].fetch(:forwarding)).to be(false)
        expect(super_node[:fields].fetch(:callee)).to eql(lambda_method.fetch(:id))
        expect(super_node[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(super_node).keys).to contain_exactly(:block)
        expect(children(super_node, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(14)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(14)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(block_node[:blocks][:body][:reachable]).to be_nil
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

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value8)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(14)
        expect(return_node[:fields].compact.size).to eq(1)
        expect(return_node[:fields].fetch(:target)).to eql(block_node.fetch(:id))
        expect(populated_blocks(return_node).keys).to contain_exactly(:value)
        expect(return_node[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(14)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(j_class[:kind]).to eq(:class)
        expect(j_class[:line]).to eql(16)
        expect(j_class[:fields].compact.size).to eq(1)
        expect(j_class[:fields].fetch(:ancestors)).to eq(%i[J Object BasicObject])
        expect(populated_blocks(j_class).keys).to contain_exactly(:constant_path, :body)
        expect(j_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(j_class, :constant_path).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(16)
        expect(constant_read_node5[:fields].compact.size).to eq(2)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:J)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node5)).to be_empty
        expect(children(j_class, :body).size).to eq(1)

        expect(j_class_scope[:kind]).to eq(:scope)
        expect(j_class_scope[:line]).to eql(16)
        expect(j_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(j_class_scope).keys).to contain_exactly(:variables, :body)
        expect(j_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(j_class_scope, :variables).size).to eq(1)

        expect(self_definition3[:kind]).to eq(:variable_definition)
        expect(self_definition3[:line]).to be_nil
        expect(self_definition3[:fields].compact.size).to eq(2)
        expect(self_definition3[:fields].fetch(:name)).to eq(:self)
        expect(self_definition3[:fields].fetch(:type)).to eq(:"#<Class:J>")
        expect(populated_blocks(self_definition3)).to be_empty
        expect(children(j_class_scope, :body).size).to eq(1)

        expect(lambda_method3[:kind]).to eq(:method_definition)
        expect(lambda_method3[:line]).to eql(17)
        expect(lambda_method3[:fields].compact.size).to eq(4)
        expect(lambda_method3[:fields].fetch(:name)).to eq(:lambda)
        expect(lambda_method3[:fields].fetch(:kind)).to eq(:def)
        expect(lambda_method3[:fields].fetch(:forwarding)).to be(false)
        expect(lambda_method3[:fields].fetch(:return_variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(lambda_method3).keys).to contain_exactly(:receiver, :block_parameter, :body)
        expect(lambda_method3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(lambda_method3, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(17)
        expect(local_variable_read_node5[:fields].compact.size).to eq(1)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(lambda_method3[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(lambda_method3, :block_parameter).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to be_nil
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(lambda_method3[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_method3, :body).size).to eq(1)

        expect(lambda_method3_scope[:kind]).to eq(:scope)
        expect(lambda_method3_scope[:line]).to eql(17)
        expect(lambda_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(lambda_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(lambda_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(lambda_method3_scope, :variables).size).to eq(3)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:"#<Class:J>")
        expect(populated_blocks(variable_definition_node8)).to be_empty

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact.size).to eq(1)
        expect(return_value9[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value9)).to be_empty

        expect(return_value10[:kind]).to eq(:variable_definition)
        expect(return_value10[:line]).to be_nil
        expect(return_value10[:fields].compact.size).to eq(1)
        expect(return_value10[:fields].fetch(:type)).to eq(:"Proc[(never) -> never]")
        expect(populated_blocks(return_value10)).to be_empty
        expect(lambda_method3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_method3_scope, :body).size).to eq(1)

        expect(super_node2[:kind]).to eq(:super)
        expect(super_node2[:line]).to eql(17)
        expect(super_node2[:fields].compact.size).to eq(3)
        expect(super_node2[:fields].fetch(:forwarding)).to be(false)
        expect(super_node2[:fields].fetch(:callee)).to eql(lambda_method.fetch(:id))
        expect(super_node2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(super_node2)).to be_empty

        expect(write_l[:kind]).to eq(:write)
        expect(write_l[:line]).to eql(19)
        expect(write_l[:fields].compact).to be_empty
        expect(populated_blocks(write_l).keys).to contain_exactly(:target, :value)
        expect(write_l[:blocks][:target][:reachable]).to be_nil
        expect(children(write_l, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(19)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(l_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_l, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(19)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:lambda)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(lambda_method2.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(19)
        expect(constant_read_node6[:fields].compact.size).to eq(4)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:I)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node6[:fields].fetch(:type)).to eq(:"#<Class:I>")
        expect(constant_read_node6[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node6)).to be_empty

        expect(write_n[:kind]).to eq(:write)
        expect(write_n[:line]).to eql(20)
        expect(write_n[:fields].compact).to be_empty
        expect(populated_blocks(write_n).keys).to contain_exactly(:target, :value)
        expect(write_n[:blocks][:target][:reachable]).to be_nil
        expect(children(write_n, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(20)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(n_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_n, :value).size).to eq(1)

        expect(call_call[:kind]).to eq(:call)
        expect(call_call[:line]).to eql(20)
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

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(20)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(l_definition.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(call_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(20)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(20)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(write_o[:kind]).to eq(:write)
        expect(write_o[:line]).to eql(21)
        expect(write_o[:fields].compact).to be_empty
        expect(populated_blocks(write_o).keys).to contain_exactly(:target, :value)
        expect(write_o[:blocks][:target][:reachable]).to be_nil
        expect(children(write_o, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(21)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(o_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_o, :value).size).to eq(1)

        expect(call_call2[:kind]).to eq(:call)
        expect(call_call2[:line]).to eql(21)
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

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(21)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(l_definition.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:"Proc[(Int32) -> Int32]")
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(call_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_call2, :arguments).size).to eq(2)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(21)
        expect(argument_node5[:fields].compact.size).to eq(1)
        expect(argument_node5[:fields].fetch(:parameter)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(21)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(21)
        expect(argument_node6[:fields].compact.size).to eq(1)
        expect(argument_node6[:fields].fetch(:parameter)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(21)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(4)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(write_m[:kind]).to eq(:write)
        expect(write_m[:line]).to eql(22)
        expect(write_m[:fields].compact).to be_empty
        expect(populated_blocks(write_m).keys).to contain_exactly(:target, :value)
        expect(write_m[:blocks][:target][:reachable]).to be_nil
        expect(children(write_m, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(22)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(m_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_m, :value).size).to eq(1)

        expect(lambda_call[:kind]).to eq(:call)
        expect(lambda_call[:line]).to eql(22)
        expect(lambda_call[:fields].compact.size).to eq(6)
        expect(lambda_call[:fields].fetch(:name)).to eq(:lambda)
        expect(lambda_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(lambda_call[:fields].fetch(:forwarding)).to be(false)
        expect(lambda_call[:fields].fetch(:attribute_write)).to be(false)
        expect(lambda_call[:fields].fetch(:callee)).to eql(lambda_method3.fetch(:id))
        expect(lambda_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(lambda_call).keys).to contain_exactly(:receiver, :block)
        expect(lambda_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(lambda_call, :receiver).size).to eq(1)

        expect(constant_read_node7[:kind]).to eq(:constant_read)
        expect(constant_read_node7[:line]).to eql(22)
        expect(constant_read_node7[:fields].compact.size).to eq(4)
        expect(constant_read_node7[:fields].fetch(:name)).to eq(:J)
        expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node7[:fields].fetch(:type)).to eq(:"#<Class:J>")
        expect(constant_read_node7[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node7)).to be_empty
        expect(children(lambda_call, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(22)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value11.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node2, :positional_parameters).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to eql(22)
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(block_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(22)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(2)

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(1)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(return_value11[:kind]).to eq(:variable_definition)
        expect(return_value11[:line]).to be_nil
        expect(return_value11[:fields].compact).to be_empty
        expect(populated_blocks(return_value11)).to be_empty
        expect(block_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(22)
        expect(local_variable_read_node8[:fields].compact.size).to eq(1)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node8)).to be_empty
      end
    end

    context "with super without arguments to a native method with an argument that may be nil and a row for nil" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          class << self
            Primitive.native_def :add, function: :add_int, returns: Int, parameters: { other: Int }
            Primitive.native_def :add, function: :add_nil, returns: nil, parameters: { other: nil }
          end
        end
        class B < A
          def self.add(other) = super
        end
        t = true
        a = (t ? 1 : nil)
        r = B.add(a)
      RUBY

      let(:a_class) { statements.fetch(2) }
      let(:a_class_scope) { children(a_class, :body).fetch(0) }
      let(:self_definition2) { children(a_class_scope, :variables).fetch(0) }
      let(:singleton_class_node) { children(a_class_scope, :body).fetch(0) }
      let(:singleton_class_scope) { children(singleton_class_node, :body).fetch(0) }
      let(:add_method) { children(singleton_class_scope, :body).fetch(0) }
      let(:add_method_scope) { children(add_method, :body).fetch(0) }
      let(:return_value) { children(add_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(add_method_scope, :variables).fetch(1) }
      let(:add_method2) { children(singleton_class_scope, :body).fetch(1) }
      let(:add_method2_scope) { children(add_method2, :body).fetch(0) }
      let(:return_value2) { children(add_method2_scope, :variables).fetch(2) }
      let(:other_definition2) { children(add_method2_scope, :variables).fetch(1) }
      let(:b_class) { statements.fetch(3) }
      let(:b_class_scope) { children(b_class, :body).fetch(0) }
      let(:add_method3) { children(b_class_scope, :body).fetch(0) }
      let(:add_method3_scope) { children(add_method3, :body).fetch(0) }
      let(:return_value3) { children(add_method3_scope, :variables).fetch(2) }
      let(:self_definition3) { children(b_class_scope, :variables).fetch(0) }
      let(:other_definition3) { children(add_method3_scope, :variables).fetch(1) }
      let(:return_value4) { children(add_method3_scope, :variables).fetch(3) }
      let(:t_definition) { variable_definitions.fetch(1) }
      let(:a_definition) { variable_definitions.fetch(2) }
      let(:r_definition) { variable_definitions.fetch(3) }
      let(:super_node) { children(add_method3_scope, :body).fetch(0) }
      let(:write_t) { statements.fetch(4) }
      let(:write_a) { statements.fetch(5) }
      let(:write_r) { statements.fetch(6) }
      let(:add_call) { children(write_r, :value).fetch(0) }
      let(:constant_read_node) { children(a_class, :constant_path).fetch(0) }
      let(:local_variable_read_node) { children(singleton_class_node, :expression).fetch(0) }
      let(:variable_definition_node) { children(singleton_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(add_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(add_method_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(add_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(add_method2_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(b_class, :constant_path).fetch(0) }
      let(:add_method3_block_names) { %i[receiver positional_parameters block_parameter body] }
      let(:local_variable_read_node2) { children(add_method3, :receiver).fetch(0) }
      let(:parameter_node3) { children(add_method3, :positional_parameters).fetch(0) }
      let(:parameter_node4) { children(add_method3, :block_parameter).fetch(0) }
      let(:variable_definition_node4) { children(add_method3_scope, :variables).fetch(0) }
      let(:argument_node) { children(super_node, :arguments).fetch(0) }
      let(:local_variable_read_node3) { children(argument_node, :value).fetch(0) }
      let(:nil_argument_path_node) { children(super_node, :nil_argument_paths).fetch(0) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_a, :target).fetch(0) }
      let(:if_node) { children(write_a, :value).fetch(0) }
      let(:local_variable_read_node4) { children(if_node, :predicate).fetch(0) }
      let(:integer_node) { children(if_node, :statements).fetch(0) }
      let(:nil_node) { children(if_node, :subsequent).fetch(0) }
      let(:local_variable_target_node3) { children(write_r, :target).fetch(0) }
      let(:constant_read_node3) { children(add_call, :receiver).fetch(0) }
      let(:argument_node2) { children(add_call, :arguments).fetch(0) }
      let(:local_variable_read_node5) { children(argument_node2, :value).fetch(0) }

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
        expect(r_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(r_definition)).to be_empty
        expect(statements.drop(2).size).to eq(5)

        expect(a_class[:kind]).to eq(:class)
        expect(a_class[:line]).to eql(5)
        expect(a_class[:fields].compact.size).to eq(1)
        expect(a_class[:fields].fetch(:ancestors)).to eq(%i[A Object BasicObject])
        expect(populated_blocks(a_class).keys).to contain_exactly(:constant_path, :body)
        expect(a_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(a_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(a_class, :body).size).to eq(1)

        expect(a_class_scope[:kind]).to eq(:scope)
        expect(a_class_scope[:line]).to eql(5)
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
        expect(children(a_class_scope, :body).size).to eq(1)

        expect(singleton_class_node[:kind]).to eq(:singleton_class)
        expect(singleton_class_node[:line]).to eql(6)
        expect(singleton_class_node[:fields].compact).to be_empty
        expect(populated_blocks(singleton_class_node).keys).to contain_exactly(:expression, :body)
        expect(singleton_class_node[:blocks][:expression][:reachable]).to be_nil
        expect(children(singleton_class_node, :expression).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(children(singleton_class_node, :body).size).to eq(1)

        expect(singleton_class_scope[:kind]).to eq(:scope)
        expect(singleton_class_scope[:line]).to eql(6)
        expect(singleton_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(singleton_class_scope).keys).to contain_exactly(:variables, :body)
        expect(singleton_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(singleton_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:#<Class:A>>")
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(children(singleton_class_scope, :body).size).to eq(2)

        expect(add_method[:kind]).to eq(:method_definition)
        expect(add_method[:line]).to eql(7)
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
        expect(parameter_node[:line]).to eql(7)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(add_method[:blocks][:body][:reachable]).to be_nil
        expect(children(add_method, :body).size).to eq(1)

        expect(add_method_scope[:kind]).to eq(:scope)
        expect(add_method_scope[:line]).to eql(7)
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
        expect(add_method2[:line]).to eql(8)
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
        expect(parameter_node2[:line]).to eql(8)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(add_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(add_method2, :body).size).to eq(1)

        expect(add_method2_scope[:kind]).to eq(:scope)
        expect(add_method2_scope[:line]).to eql(8)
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

        expect(b_class[:kind]).to eq(:class)
        expect(b_class[:line]).to eql(11)
        expect(b_class[:fields].compact.size).to eq(1)
        expect(b_class[:fields].fetch(:ancestors)).to eq(%i[B A Object BasicObject])
        expect(populated_blocks(b_class).keys).to contain_exactly(:constant_path, :body)
        expect(b_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(b_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(11)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(b_class, :body).size).to eq(1)

        expect(b_class_scope[:kind]).to eq(:scope)
        expect(b_class_scope[:line]).to eql(11)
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
        expect(children(b_class_scope, :body).size).to eq(1)

        expect(add_method3[:kind]).to eq(:method_definition)
        expect(add_method3[:line]).to eql(12)
        expect(add_method3[:fields].compact.size).to eq(4)
        expect(add_method3[:fields].fetch(:name)).to eq(:add)
        expect(add_method3[:fields].fetch(:kind)).to eq(:def)
        expect(add_method3[:fields].fetch(:forwarding)).to be(false)
        expect(add_method3[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(add_method3).keys).to contain_exactly(*add_method3_block_names)
        expect(add_method3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(add_method3, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(12)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(add_method3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(add_method3, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(12)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(other_definition3.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(add_method3[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(add_method3, :block_parameter).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to be_nil
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(children(add_method3, :body).size).to eq(1)

        expect(add_method3_scope[:kind]).to eq(:scope)
        expect(add_method3_scope[:line]).to eql(12)
        expect(add_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(add_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(add_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(add_method3_scope, :variables).size).to eq(4)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(other_definition3[:kind]).to eq(:variable_definition)
        expect(other_definition3[:line]).to be_nil
        expect(other_definition3[:fields].compact.size).to eq(2)
        expect(other_definition3[:fields].fetch(:name)).to eq(:other)
        expect(other_definition3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(other_definition3)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value3)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value4)).to be_empty
        expect(children(add_method3_scope, :body).size).to eq(1)

        expect(super_node[:kind]).to eq(:super)
        expect(super_node[:line]).to eql(12)
        expect(super_node[:fields].compact.size).to eq(3)
        expect(super_node[:fields].fetch(:forwarding)).to be(false)
        expect(super_node[:fields].fetch(:callee)).to eql(add_method.fetch(:id))
        expect(super_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(super_node).keys).to contain_exactly(:arguments, :nil_argument_paths)
        expect(super_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(super_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(12)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(12)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(other_definition3.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(super_node[:blocks][:nil_argument_paths][:reachable]).to be_nil
        expect(children(super_node, :nil_argument_paths).size).to eq(1)

        expect(nil_argument_path_node[:kind]).to eq(:nil_argument_path)
        expect(nil_argument_path_node[:line]).to eql(12)
        expect(nil_argument_path_node[:fields].compact.size).to eq(2)
        expect(nil_argument_path_node[:fields].fetch(:nil_arguments)).to match([eql(0)])
        expect(nil_argument_path_node[:fields].fetch(:callee)).to eql(add_method2.fetch(:id))
        expect(populated_blocks(nil_argument_path_node)).to be_empty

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

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(16)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(16)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_r, :value).size).to eq(1)

        expect(add_call[:kind]).to eq(:call)
        expect(add_call[:line]).to eql(16)
        expect(add_call[:fields].compact.size).to eq(6)
        expect(add_call[:fields].fetch(:name)).to eq(:add)
        expect(add_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(add_call[:fields].fetch(:forwarding)).to be(false)
        expect(add_call[:fields].fetch(:attribute_write)).to be(false)
        expect(add_call[:fields].fetch(:callee)).to eql(add_method3.fetch(:id))
        expect(add_call[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(add_call).keys).to contain_exactly(:receiver, :arguments)
        expect(add_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(add_call, :receiver).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(16)
        expect(constant_read_node3[:fields].compact.size).to eq(4)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node3[:fields].fetch(:type)).to eq(:"#<Class:B>")
        expect(constant_read_node3[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(add_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(add_call, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(16)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(other_definition3.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(16)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
      end
    end
  end
end
