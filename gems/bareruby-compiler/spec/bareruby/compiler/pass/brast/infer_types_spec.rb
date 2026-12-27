# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../support/brast_tree"

# Long examples keep all checks for one input together so the compiler runs once per input.
RSpec.describe BareRuby::Compiler::Pass::BRAST::InferTypes do
  include BrastTree

  describe "#run" do
    subject(:pass) { described_class.new(bareruby_ast).run }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("main.rb").run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:prelude) { "class BasicObject\nend\nclass Object < BasicObject\nend\n" }

    let(:tree) { pass.result.to_tree }
    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:statements) { children(scope, :body) }
    let(:variable_definitions) { children(scope, :variables) }
    let(:self_definition) { variable_definitions.fetch(0) }

    let(:true_kind) { true.to_s.to_sym }
    let(:false_kind) { false.to_s.to_sym }

    context "with the definitions of BasicObject and Object" do
      let(:source) { prelude }
      let(:class_node) { statements.fetch(0) }
      let(:constant_read_node) { children(class_node, :constant_path).fetch(0) }
      let(:scope_node) { children(class_node, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }
      let(:class_node2) { statements.fetch(1) }
      let(:constant_read_node2) { children(class_node2, :constant_path).fetch(0) }
      let(:scope_node2) { children(class_node2, :body).fetch(0) }
      let(:variable_definition_node2) { children(scope_node2, :variables).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(tree[:kind]).to eq(:root)
        expect(tree[:line]).to be_nil
        expect(tree[:fields].compact).to be_empty
        expect(children(tree, :programs).size).to eq(1)

        expect(program[:kind]).to eq(:program)
        expect(program[:line]).to eql(1)
        expect(program[:fields].compact.size).to eq(1)
        expect(program[:fields].fetch(:path)).to eq("main.rb")
        expect(children(program, :scope).size).to eq(1)

        expect(scope[:kind]).to eq(:scope)
        expect(scope[:line]).to eql(1)
        expect(scope[:fields].compact).to be_empty
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(2)

        expect(class_node[:kind]).to eq(:class)
        expect(class_node[:line]).to eql(1)
        expect(class_node[:fields].compact.size).to eq(2)
        expect(class_node[:fields].fetch(:type)).to eq(:nil)
        expect(class_node[:fields].fetch(:ancestors)).to eq(%i[BasicObject])
        expect(populated_blocks(class_node).keys).to contain_exactly(:constant_path, :body)
        expect(class_node[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(class_node, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:BasicObject)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(class_node[:blocks][:body][:reachable]).to be_nil
        expect(children(class_node, :body).size).to eq(1)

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
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:BasicObject>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(class_node2[:kind]).to eq(:class)
        expect(class_node2[:line]).to eql(3)
        expect(class_node2[:fields].compact.size).to eq(2)
        expect(class_node2[:fields].fetch(:type)).to eq(:nil)
        expect(class_node2[:fields].fetch(:ancestors)).to eq(%i[Object BasicObject])
        expect(populated_blocks(class_node2).keys).to contain_exactly(:constant_path, :body)
        expect(class_node2[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(class_node2, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(3)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Object)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(class_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(class_node2, :body).size).to eq(1)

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
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:Object>")
        expect(populated_blocks(variable_definition_node2)).to be_empty
      end
    end

    context "with a class with a superclass, an include and an extend in its body" do
      let(:source) { <<~RUBY }
        #{prelude}
        module M
        end
        class A < Object
          include M
          extend M
          C
        end
      RUBY

      let(:m_module) { statements.fetch(2) }
      let(:a_class) { statements.fetch(3) }
      let(:constant_read_node) { children(m_module, :constant_path).fetch(0) }
      let(:scope_node) { children(m_module, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node2) { children(a_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(a_class, :body).fetch(0) }
      let(:variable_definition_node2) { children(scope_node2, :variables).fetch(0) }
      let(:nil_node) { children(scope_node2, :body).fetch(0) }
      let(:nil_node2) { children(scope_node2, :body).fetch(1) }
      let(:constant_read_node3) { children(scope_node2, :body).fetch(2) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.drop(2).size).to eq(2)

        expect(m_module[:kind]).to eq(:module)
        expect(m_module[:line]).to eql(6)
        expect(m_module[:fields]).to eq(type: :nil)
        expect(populated_blocks(m_module).keys).to contain_exactly(:constant_path, :body)
        expect(m_module[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(m_module, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(6)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:M)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(m_module[:blocks][:body][:reachable]).to be_nil
        expect(children(m_module, :body).size).to eq(1)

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
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:M>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(a_class[:kind]).to eq(:class)
        expect(a_class[:line]).to eql(8)
        expect(a_class[:fields].compact.size).to eq(1)
        expect(a_class[:fields].fetch(:ancestors)).to eq(%i[A M Object BasicObject])
        expect(populated_blocks(a_class).keys).to contain_exactly(:constant_path, :body)
        expect(a_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(a_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(8)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(a_class[:blocks][:body][:reachable]).to be_nil
        expect(children(a_class, :body).size).to eq(1)

        expect(scope_node2[:kind]).to eq(:scope)
        expect(scope_node2[:line]).to eql(8)
        expect(scope_node2[:fields].compact).to be_empty
        expect(populated_blocks(scope_node2).keys).to contain_exactly(:variables, :body)
        expect(scope_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node2, :variables).size).to eq(1)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:A>")
        expect(populated_blocks(variable_definition_node2)).to be_empty
        expect(scope_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(scope_node2, :body).size).to eq(3)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(9)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(10)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(11)
        expect(constant_read_node3[:fields].compact.size).to eq(3)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:C)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node3[:fields].fetch(:owners)).to be_empty
        expect(populated_blocks(constant_read_node3)).to be_empty
      end
    end

    context "with a class in the body of a module" do
      let(:source) { <<~RUBY }
        #{prelude}
        module M
          class C
          end
        end
      RUBY

      let(:m_module) { statements.fetch(2) }
      let(:constant_read_node) { children(m_module, :constant_path).fetch(0) }
      let(:scope_node) { children(m_module, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }
      let(:class_node) { children(scope_node, :body).fetch(0) }
      let(:constant_read_node2) { children(class_node, :constant_path).fetch(0) }
      let(:scope_node2) { children(class_node, :body).fetch(0) }
      let(:variable_definition_node2) { children(scope_node2, :variables).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.drop(2).size).to eq(1)

        expect(m_module[:kind]).to eq(:module)
        expect(m_module[:line]).to eql(6)
        expect(m_module[:fields]).to eq(type: :nil)
        expect(populated_blocks(m_module).keys).to contain_exactly(:constant_path, :body)
        expect(m_module[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(m_module, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(6)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:M)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(m_module[:blocks][:body][:reachable]).to be_nil
        expect(children(m_module, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(6)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables, :body)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:M>")
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(scope_node[:blocks][:body][:reachable]).to be_nil
        expect(children(scope_node, :body).size).to eq(1)

        expect(class_node[:kind]).to eq(:class)
        expect(class_node[:line]).to eql(7)
        expect(class_node[:fields].compact.size).to eq(2)
        expect(class_node[:fields].fetch(:type)).to eq(:nil)
        expect(class_node[:fields].fetch(:ancestors)).to eq(%i[M::C Object BasicObject])
        expect(populated_blocks(class_node).keys).to contain_exactly(:constant_path, :body)
        expect(class_node[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(class_node, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(7)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:C)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(class_node[:blocks][:body][:reachable]).to be_nil
        expect(children(class_node, :body).size).to eq(1)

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
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:M::C>")
        expect(populated_blocks(variable_definition_node2)).to be_empty
      end
    end

    context "with undef_method of two names" do
      let(:source) { <<~RUBY }
        #{prelude}
        undef_method :a, :b
      RUBY

      let(:method_definition_node) { statements.drop(2).fetch(0) }
      let(:method_definition_node2) { statements.drop(2).fetch(1) }

      it do
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.drop(2).size).to eq(2)

        expect(method_definition_node[:kind]).to eq(:method_definition)
        expect(method_definition_node[:line]).to eql(6)
        expect(method_definition_node[:fields].compact.size).to eq(3)
        expect(method_definition_node[:fields].fetch(:name)).to eq(:a)
        expect(method_definition_node[:fields].fetch(:kind)).to eq(:undef_method)
        expect(method_definition_node[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(method_definition_node)).to be_empty

        expect(method_definition_node2[:kind]).to eq(:method_definition)
        expect(method_definition_node2[:line]).to eql(6)
        expect(method_definition_node2[:fields].compact.size).to eq(3)
        expect(method_definition_node2[:fields].fetch(:name)).to eq(:b)
        expect(method_definition_node2[:fields].fetch(:kind)).to eq(:undef_method)
        expect(method_definition_node2[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(method_definition_node2)).to be_empty
      end
    end

    context "with calls of a method on a 32-bit and then on a 64-bit integer argument" do
      let(:source) { <<~RUBY }
        #{prelude}
        def id(x) = x
        a = id(1)
        b = id(3_000_000_000)
      RUBY

      let(:id_method) { statements.fetch(2) }
      let(:id_method_scope) { children(id_method, :body).fetch(0) }
      let(:return_value) { children(id_method_scope, :variables).fetch(2) }
      let(:x_definition) { children(id_method_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:b_definition) { variable_definitions.fetch(2) }
      let(:write_a) { statements.fetch(3) }
      let(:write_b) { statements.fetch(4) }
      let(:parameter_node) { children(id_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node) { children(id_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(id_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:call_node) { children(write_a, :value).fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_b, :target).fetch(0) }
      let(:call_node2) { children(write_b, :value).fetch(0) }
      let(:argument_node2) { children(call_node2, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }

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
        expect(statements.drop(2).size).to eq(3)

        expect(id_method[:kind]).to eq(:method_definition)
        expect(id_method[:line]).to eql(6)
        expect(id_method[:fields].compact.size).to eq(4)
        expect(id_method[:fields].fetch(:name)).to eq(:id)
        expect(id_method[:fields].fetch(:kind)).to eq(:def)
        expect(id_method[:fields].fetch(:forwarding)).to be(false)
        expect(id_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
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
        expect(x_definition[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(x_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(return_value)).to be_empty
        expect(id_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(id_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(local_variable_read_node)).to be_empty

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
        expect(children(write_a, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(7)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:id)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(id_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(call_node).keys).to contain_exactly(:arguments)
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(7)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(7)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(8)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(8)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_b, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(8)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:id)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(id_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:arguments)
        expect(call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(8)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(8)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(3_000_000_000)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with calls of a method on an integer, a float and a boolean argument" do
      let(:source) { <<~RUBY }
        #{prelude}
        def id(x) = x
        a = id(1)
        b = id(1.0)
        c = id(true)
      RUBY

      let(:id_method) { statements.fetch(2) }
      let(:id_method_scope) { children(id_method, :body).fetch(0) }
      let(:return_value) { children(id_method_scope, :variables).fetch(2) }
      let(:x_definition) { children(id_method_scope, :variables).fetch(1) }
      let(:id_method2) { statements.fetch(3) }
      let(:id_method2_scope) { children(id_method2, :body).fetch(0) }
      let(:return_value2) { children(id_method2_scope, :variables).fetch(2) }
      let(:x_definition2) { children(id_method2_scope, :variables).fetch(1) }
      let(:id_method3) { statements.fetch(4) }
      let(:id_method3_scope) { children(id_method3, :body).fetch(0) }
      let(:return_value3) { children(id_method3_scope, :variables).fetch(2) }
      let(:x_definition3) { children(id_method3_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:b_definition) { variable_definitions.fetch(2) }
      let(:c_definition) { variable_definitions.fetch(3) }
      let(:write_a) { statements.fetch(5) }
      let(:write_b) { statements.fetch(6) }
      let(:write_c) { statements.fetch(7) }
      let(:parameter_node) { children(id_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node) { children(id_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(id_method_scope, :body).fetch(0) }
      let(:parameter_node2) { children(id_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(id_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(id_method2_scope, :body).fetch(0) }
      let(:parameter_node3) { children(id_method3, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(id_method3_scope, :variables).fetch(0) }
      let(:local_variable_read_node3) { children(id_method3_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:call_node) { children(write_a, :value).fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_b, :target).fetch(0) }
      let(:call_node2) { children(write_b, :value).fetch(0) }
      let(:argument_node2) { children(call_node2, :arguments).fetch(0) }
      let(:float_node) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_c, :target).fetch(0) }
      let(:call_node3) { children(write_c, :value).fetch(0) }
      let(:argument_node3) { children(call_node3, :arguments).fetch(0) }
      let(:true_kind_node) { children(argument_node3, :value).fetch(0) }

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
        expect(c_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(c_definition)).to be_empty
        expect(statements.drop(2).size).to eq(6)

        expect(id_method[:kind]).to eq(:method_definition)
        expect(id_method[:line]).to eql(6)
        expect(id_method[:fields].compact.size).to eq(4)
        expect(id_method[:fields].fetch(:name)).to eq(:id)
        expect(id_method[:fields].fetch(:kind)).to eq(:def)
        expect(id_method[:fields].fetch(:forwarding)).to be(false)
        expect(id_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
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
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(id_method2[:kind]).to eq(:method_definition)
        expect(id_method2[:line]).to eql(6)
        expect(id_method2[:fields].compact.size).to eq(4)
        expect(id_method2[:fields].fetch(:name)).to eq(:id)
        expect(id_method2[:fields].fetch(:kind)).to eq(:def)
        expect(id_method2[:fields].fetch(:forwarding)).to be(false)
        expect(id_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(id_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(id_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(id_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(6)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(id_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(id_method2, :body).size).to eq(1)

        expect(id_method2_scope[:kind]).to eq(:scope)
        expect(id_method2_scope[:line]).to eql(6)
        expect(id_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(id_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(id_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(id_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(2)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(x_definition2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value2)).to be_empty
        expect(id_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(id_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(6)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(id_method3[:kind]).to eq(:method_definition)
        expect(id_method3[:line]).to eql(6)
        expect(id_method3[:fields].compact.size).to eq(4)
        expect(id_method3[:fields].fetch(:name)).to eq(:id)
        expect(id_method3[:fields].fetch(:kind)).to eq(:def)
        expect(id_method3[:fields].fetch(:forwarding)).to be(false)
        expect(id_method3[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(id_method3).keys).to contain_exactly(:positional_parameters, :body)
        expect(id_method3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(id_method3, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(6)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(x_definition3.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(id_method3[:blocks][:body][:reachable]).to be_nil
        expect(children(id_method3, :body).size).to eq(1)

        expect(id_method3_scope[:kind]).to eq(:scope)
        expect(id_method3_scope[:line]).to eql(6)
        expect(id_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(id_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(id_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(id_method3_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(x_definition3[:kind]).to eq(:variable_definition)
        expect(x_definition3[:line]).to be_nil
        expect(x_definition3[:fields].compact.size).to eq(2)
        expect(x_definition3[:fields].fetch(:name)).to eq(:x)
        expect(x_definition3[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(x_definition3)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(return_value3)).to be_empty
        expect(id_method3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(id_method3_scope, :body).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(6)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(x_definition3.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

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
        expect(children(write_a, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(7)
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
        expect(argument_node[:line]).to eql(7)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(7)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(8)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(8)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_b, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(8)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:id)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(id_method2.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:arguments)
        expect(call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(8)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(8)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.0")
        expect(populated_blocks(float_node)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(9)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(9)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_c, :value).size).to eq(1)

        expect(call_node3[:kind]).to eq(:call)
        expect(call_node3[:line]).to eql(9)
        expect(call_node3[:fields].compact.size).to eq(6)
        expect(call_node3[:fields].fetch(:name)).to eq(:id)
        expect(call_node3[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node3[:fields].fetch(:forwarding)).to be(false)
        expect(call_node3[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node3[:fields].fetch(:callee)).to eql(id_method3.fetch(:id))
        expect(call_node3[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(call_node3).keys).to contain_exactly(:arguments)
        expect(call_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node3, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(9)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(x_definition3.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(9)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty
      end
    end

    context "with calls of a method on an unsigned and then on a signed integer argument" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Integer
          Primitive.native_def :byte, function: :byte, returns: Byte, parameters: {}
        end
        def id(x) = x
        id(1.byte)
        id(1)
      RUBY

      let(:integer_class) { statements.fetch(2) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:byte_method) { children(integer_class_scope, :body).fetch(0) }
      let(:byte_method_scope) { children(byte_method, :body).fetch(0) }
      let(:return_value) { children(byte_method_scope, :variables).fetch(1) }
      let(:id_method) { statements.fetch(3) }
      let(:id_method_scope) { children(id_method, :body).fetch(0) }
      let(:return_value2) { children(id_method_scope, :variables).fetch(2) }
      let(:x_definition) { children(id_method_scope, :variables).fetch(1) }
      let(:id_method2) { statements.fetch(4) }
      let(:id_method2_scope) { children(id_method2, :body).fetch(0) }
      let(:return_value3) { children(id_method2_scope, :variables).fetch(2) }
      let(:x_definition2) { children(id_method2_scope, :variables).fetch(1) }
      let(:id_call) { statements.fetch(5) }
      let(:id_call2) { statements.fetch(6) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(byte_method_scope, :variables).fetch(0) }
      let(:parameter_node) { children(id_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(id_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(id_method_scope, :body).fetch(0) }
      let(:parameter_node2) { children(id_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(id_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(id_method2_scope, :body).fetch(0) }
      let(:argument_node) { children(id_call, :arguments).fetch(0) }
      let(:call_node) { children(argument_node, :value).fetch(0) }
      let(:integer_node) { children(call_node, :receiver).fetch(0) }
      let(:argument_node2) { children(id_call2, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.drop(2).size).to eq(5)

        expect(integer_class[:kind]).to eq(:class)
        expect(integer_class[:line]).to eql(6)
        expect(integer_class[:fields].compact.size).to eq(1)
        expect(integer_class[:fields].fetch(:ancestors)).to eq(%i[Integer Object BasicObject])
        expect(populated_blocks(integer_class).keys).to contain_exactly(:constant_path, :body)
        expect(integer_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(integer_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(6)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Integer)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(integer_class, :body).size).to eq(1)

        expect(integer_class_scope[:kind]).to eq(:scope)
        expect(integer_class_scope[:line]).to eql(6)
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

        expect(byte_method[:kind]).to eq(:method_definition)
        expect(byte_method[:line]).to eql(7)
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
        expect(byte_method_scope[:line]).to eql(7)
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

        expect(id_method[:kind]).to eq(:method_definition)
        expect(id_method[:line]).to eql(9)
        expect(id_method[:fields].compact.size).to eq(4)
        expect(id_method[:fields].fetch(:name)).to eq(:id)
        expect(id_method[:fields].fetch(:kind)).to eq(:def)
        expect(id_method[:fields].fetch(:forwarding)).to be(false)
        expect(id_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(id_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(id_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(id_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(9)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(id_method[:blocks][:body][:reachable]).to be_nil
        expect(children(id_method, :body).size).to eq(1)

        expect(id_method_scope[:kind]).to eq(:scope)
        expect(id_method_scope[:line]).to eql(9)
        expect(id_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(id_method_scope).keys).to contain_exactly(:variables, :body)
        expect(id_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(id_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:UInt8)
        expect(populated_blocks(x_definition)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:UInt8)
        expect(populated_blocks(return_value2)).to be_empty
        expect(id_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(id_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(9)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:UInt8)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(id_method2[:kind]).to eq(:method_definition)
        expect(id_method2[:line]).to eql(9)
        expect(id_method2[:fields].compact.size).to eq(4)
        expect(id_method2[:fields].fetch(:name)).to eq(:id)
        expect(id_method2[:fields].fetch(:kind)).to eq(:def)
        expect(id_method2[:fields].fetch(:forwarding)).to be(false)
        expect(id_method2[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(id_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(id_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(id_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(9)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(id_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(id_method2, :body).size).to eq(1)

        expect(id_method2_scope[:kind]).to eq(:scope)
        expect(id_method2_scope[:line]).to eql(9)
        expect(id_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(id_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(id_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(id_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(2)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(x_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty
        expect(id_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(id_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(9)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(id_call[:kind]).to eq(:call)
        expect(id_call[:line]).to eql(10)
        expect(id_call[:fields].compact.size).to eq(6)
        expect(id_call[:fields].fetch(:name)).to eq(:id)
        expect(id_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(id_call[:fields].fetch(:forwarding)).to be(false)
        expect(id_call[:fields].fetch(:attribute_write)).to be(false)
        expect(id_call[:fields].fetch(:callee)).to eql(id_method.fetch(:id))
        expect(id_call[:fields].fetch(:type)).to eq(:UInt8)
        expect(populated_blocks(id_call).keys).to contain_exactly(:arguments)
        expect(id_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(id_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(10)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(10)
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
        expect(integer_node[:line]).to eql(10)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(id_call2[:kind]).to eq(:call)
        expect(id_call2[:line]).to eql(11)
        expect(id_call2[:fields].compact.size).to eq(6)
        expect(id_call2[:fields].fetch(:name)).to eq(:id)
        expect(id_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(id_call2[:fields].fetch(:forwarding)).to be(false)
        expect(id_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(id_call2[:fields].fetch(:callee)).to eql(id_method2.fetch(:id))
        expect(id_call2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(id_call2).keys).to contain_exactly(:arguments)
        expect(id_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(id_call2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(11)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(11)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with calls on an integer and a float argument of a method that returns with return" do
      let(:source) { <<~RUBY }
        #{prelude}
        def id(x)
          return x
        end
        id(1)
        id(1.0)
      RUBY

      let(:id_method) { statements.fetch(2) }
      let(:id_method_scope) { children(id_method, :body).fetch(0) }
      let(:return_value) { children(id_method_scope, :variables).fetch(2) }
      let(:x_definition) { children(id_method_scope, :variables).fetch(1) }
      let(:id_method2) { statements.fetch(3) }
      let(:id_method2_scope) { children(id_method2, :body).fetch(0) }
      let(:return_value2) { children(id_method2_scope, :variables).fetch(2) }
      let(:x_definition2) { children(id_method2_scope, :variables).fetch(1) }
      let(:id_call) { statements.fetch(4) }
      let(:id_call2) { statements.fetch(5) }
      let(:parameter_node) { children(id_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node) { children(id_method_scope, :variables).fetch(0) }
      let(:return_node) { children(id_method_scope, :body).fetch(0) }
      let(:local_variable_read_node) { children(return_node, :value).fetch(0) }
      let(:parameter_node2) { children(id_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(id_method2_scope, :variables).fetch(0) }
      let(:return_node2) { children(id_method2_scope, :body).fetch(0) }
      let(:local_variable_read_node2) { children(return_node2, :value).fetch(0) }
      let(:argument_node) { children(id_call, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(id_call2, :arguments).fetch(0) }
      let(:float_node) { children(argument_node2, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.drop(2).size).to eq(4)

        expect(id_method[:kind]).to eq(:method_definition)
        expect(id_method[:line]).to eql(6)
        expect(id_method[:fields].compact.size).to eq(4)
        expect(id_method[:fields].fetch(:name)).to eq(:id)
        expect(id_method[:fields].fetch(:kind)).to eq(:def)
        expect(id_method[:fields].fetch(:forwarding)).to be(false)
        expect(id_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(id_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(id_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(id_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(children(id_method, :body).size).to eq(1)

        expect(id_method_scope[:kind]).to eq(:scope)
        expect(id_method_scope[:line]).to eql(6)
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

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(7)
        expect(return_node[:fields].compact.size).to eq(1)
        expect(return_node[:fields].fetch(:target)).to eql(id_method.fetch(:id))
        expect(populated_blocks(return_node).keys).to contain_exactly(:value)
        expect(return_node[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(7)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(id_method2[:kind]).to eq(:method_definition)
        expect(id_method2[:line]).to eql(6)
        expect(id_method2[:fields].compact.size).to eq(4)
        expect(id_method2[:fields].fetch(:name)).to eq(:id)
        expect(id_method2[:fields].fetch(:kind)).to eq(:def)
        expect(id_method2[:fields].fetch(:forwarding)).to be(false)
        expect(id_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(id_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(id_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(id_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(6)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(children(id_method2, :body).size).to eq(1)

        expect(id_method2_scope[:kind]).to eq(:scope)
        expect(id_method2_scope[:line]).to eql(6)
        expect(id_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(id_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(id_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(id_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(2)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(x_definition2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value2)).to be_empty
        expect(id_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(id_method2_scope, :body).size).to eq(1)

        expect(return_node2[:kind]).to eq(:return)
        expect(return_node2[:line]).to eql(7)
        expect(return_node2[:fields].compact.size).to eq(1)
        expect(return_node2[:fields].fetch(:target)).to eql(id_method2.fetch(:id))
        expect(populated_blocks(return_node2).keys).to contain_exactly(:value)
        expect(return_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node2, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(7)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(id_call[:kind]).to eq(:call)
        expect(id_call[:line]).to eql(9)
        expect(id_call[:fields].compact.size).to eq(6)
        expect(id_call[:fields].fetch(:name)).to eq(:id)
        expect(id_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(id_call[:fields].fetch(:forwarding)).to be(false)
        expect(id_call[:fields].fetch(:attribute_write)).to be(false)
        expect(id_call[:fields].fetch(:callee)).to eql(id_method.fetch(:id))
        expect(id_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(id_call).keys).to contain_exactly(:arguments)
        expect(id_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(id_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(9)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(9)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(id_call2[:kind]).to eq(:call)
        expect(id_call2[:line]).to eql(10)
        expect(id_call2[:fields].compact.size).to eq(6)
        expect(id_call2[:fields].fetch(:name)).to eq(:id)
        expect(id_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(id_call2[:fields].fetch(:forwarding)).to be(false)
        expect(id_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(id_call2[:fields].fetch(:callee)).to eql(id_method2.fetch(:id))
        expect(id_call2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(id_call2).keys).to contain_exactly(:arguments)
        expect(id_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(id_call2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(10)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(10)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.0")
        expect(populated_blocks(float_node)).to be_empty
      end
    end

    context "with calls of a method from the top level and from the body of a class" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Module < Object
        end
        class Class < Module
        end
        def me = self
        me
        class A
          me
        end
      RUBY

      let(:me_method) { statements.fetch(4) }
      let(:me_method_scope) { children(me_method, :body).fetch(0) }
      let(:return_value) { children(me_method_scope, :variables).fetch(1) }
      let(:self_definition2) { children(me_method_scope, :variables).fetch(0) }
      let(:me_method2) { statements.fetch(5) }
      let(:me_method2_scope) { children(me_method2, :body).fetch(0) }
      let(:return_value2) { children(me_method2_scope, :variables).fetch(1) }
      let(:self_definition3) { children(me_method2_scope, :variables).fetch(0) }
      let(:module_class) { statements.fetch(2) }
      let(:class_class) { statements.fetch(3) }
      let(:me_call) { statements.fetch(6) }
      let(:a_class) { statements.fetch(7) }
      let(:constant_read_node) { children(module_class, :constant_path).fetch(0) }
      let(:scope_node) { children(module_class, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node2) { children(class_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(class_class, :body).fetch(0) }
      let(:variable_definition_node2) { children(scope_node2, :variables).fetch(0) }
      let(:local_variable_read_node) { children(me_method_scope, :body).fetch(0) }
      let(:local_variable_read_node2) { children(me_method2_scope, :body).fetch(0) }
      let(:constant_read_node3) { children(a_class, :constant_path).fetch(0) }
      let(:scope_node3) { children(a_class, :body).fetch(0) }
      let(:variable_definition_node3) { children(scope_node3, :variables).fetch(0) }
      let(:call_node) { children(scope_node3, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.drop(2).size).to eq(6)

        expect(module_class[:kind]).to eq(:class)
        expect(module_class[:line]).to eql(6)
        expect(module_class[:fields].compact.size).to eq(2)
        expect(module_class[:fields].fetch(:type)).to eq(:nil)
        expect(module_class[:fields].fetch(:ancestors)).to eq(%i[Module Object BasicObject])
        expect(populated_blocks(module_class).keys).to contain_exactly(:constant_path, :body)
        expect(module_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(module_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(6)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Module)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(module_class[:blocks][:body][:reachable]).to be_nil
        expect(children(module_class, :body).size).to eq(1)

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
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Module>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(class_class[:kind]).to eq(:class)
        expect(class_class[:line]).to eql(8)
        expect(class_class[:fields].compact.size).to eq(2)
        expect(class_class[:fields].fetch(:type)).to eq(:nil)
        expect(class_class[:fields].fetch(:ancestors)).to eq(%i[Class Module Object BasicObject])
        expect(populated_blocks(class_class).keys).to contain_exactly(:constant_path, :body)
        expect(class_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(class_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(8)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Class)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(class_class[:blocks][:body][:reachable]).to be_nil
        expect(children(class_class, :body).size).to eq(1)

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
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:Class>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(me_method[:kind]).to eq(:method_definition)
        expect(me_method[:line]).to eql(10)
        expect(me_method[:fields].compact.size).to eq(4)
        expect(me_method[:fields].fetch(:name)).to eq(:me)
        expect(me_method[:fields].fetch(:kind)).to eq(:def)
        expect(me_method[:fields].fetch(:forwarding)).to be(false)
        expect(me_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(me_method).keys).to contain_exactly(:body)
        expect(me_method[:blocks][:body][:reachable]).to be_nil
        expect(children(me_method, :body).size).to eq(1)

        expect(me_method_scope[:kind]).to eq(:scope)
        expect(me_method_scope[:line]).to eql(10)
        expect(me_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(me_method_scope).keys).to contain_exactly(:variables, :body)
        expect(me_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(me_method_scope, :variables).size).to eq(2)

        expect(self_definition2[:kind]).to eq(:variable_definition)
        expect(self_definition2[:line]).to be_nil
        expect(self_definition2[:fields].compact.size).to eq(2)
        expect(self_definition2[:fields].fetch(:name)).to eq(:self)
        expect(self_definition2[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(return_value)).to be_empty
        expect(me_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(me_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(10)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(me_method2[:kind]).to eq(:method_definition)
        expect(me_method2[:line]).to eql(10)
        expect(me_method2[:fields].compact.size).to eq(4)
        expect(me_method2[:fields].fetch(:name)).to eq(:me)
        expect(me_method2[:fields].fetch(:kind)).to eq(:def)
        expect(me_method2[:fields].fetch(:forwarding)).to be(false)
        expect(me_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(me_method2).keys).to contain_exactly(:body)
        expect(me_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(me_method2, :body).size).to eq(1)

        expect(me_method2_scope[:kind]).to eq(:scope)
        expect(me_method2_scope[:line]).to eql(10)
        expect(me_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(me_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(me_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(me_method2_scope, :variables).size).to eq(2)

        expect(self_definition3[:kind]).to eq(:variable_definition)
        expect(self_definition3[:line]).to be_nil
        expect(self_definition3[:fields].compact.size).to eq(2)
        expect(self_definition3[:fields].fetch(:name)).to eq(:self)
        expect(self_definition3[:fields].fetch(:type)).to eq(:"#<Class:A>")
        expect(populated_blocks(self_definition3)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:"#<Class:A>")
        expect(populated_blocks(return_value2)).to be_empty
        expect(me_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(me_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(10)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:"#<Class:A>")
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(me_call[:kind]).to eq(:call)
        expect(me_call[:line]).to eql(11)
        expect(me_call[:fields].compact.size).to eq(6)
        expect(me_call[:fields].fetch(:name)).to eq(:me)
        expect(me_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(me_call[:fields].fetch(:forwarding)).to be(false)
        expect(me_call[:fields].fetch(:attribute_write)).to be(false)
        expect(me_call[:fields].fetch(:callee)).to eql(me_method.fetch(:id))
        expect(me_call[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(me_call)).to be_empty

        expect(a_class[:kind]).to eq(:class)
        expect(a_class[:line]).to eql(12)
        expect(a_class[:fields].compact.size).to eq(2)
        expect(a_class[:fields].fetch(:type)).to eq(:"#<Class:A>")
        expect(a_class[:fields].fetch(:ancestors)).to eq(%i[A Object BasicObject])
        expect(populated_blocks(a_class).keys).to contain_exactly(:constant_path, :body)
        expect(a_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(a_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(12)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(a_class[:blocks][:body][:reachable]).to be_nil
        expect(children(a_class, :body).size).to eq(1)

        expect(scope_node3[:kind]).to eq(:scope)
        expect(scope_node3[:line]).to eql(12)
        expect(scope_node3[:fields].compact).to be_empty
        expect(populated_blocks(scope_node3).keys).to contain_exactly(:variables, :body)
        expect(scope_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node3, :variables).size).to eq(1)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:A>")
        expect(populated_blocks(variable_definition_node3)).to be_empty
        expect(scope_node3[:blocks][:body][:reachable]).to be_nil
        expect(children(scope_node3, :body).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(13)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:me)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(me_method2.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:"#<Class:A>")
        expect(populated_blocks(call_node)).to be_empty
      end
    end

    context "with a call in the first body of a class of a singleton method that a later body of the class defines" do
      let(:source) { <<~RUBY }
        #{prelude}
        class A
          tag
        end
        class ::A
          def self.tag = 1
        end
      RUBY

      let(:a_class) { statements.fetch(3) }
      let(:a_class_scope) { children(a_class, :body).fetch(0) }
      let(:tag_method) { children(a_class_scope, :body).fetch(0) }
      let(:tag_method_scope) { children(tag_method, :body).fetch(0) }
      let(:return_value) { children(tag_method_scope, :variables).fetch(1) }
      let(:self_definition2) { children(a_class_scope, :variables).fetch(0) }
      let(:a_class2) { statements.fetch(2) }
      let(:constant_read_node) { children(a_class2, :constant_path).fetch(0) }
      let(:scope_node) { children(a_class2, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }
      let(:call_node) { children(scope_node, :body).fetch(0) }
      let(:constant_read_node2) { children(a_class, :constant_path).fetch(0) }
      let(:local_variable_read_node) { children(tag_method, :receiver).fetch(0) }
      let(:variable_definition_node2) { children(tag_method_scope, :variables).fetch(0) }
      let(:integer_node) { children(tag_method_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.drop(2).size).to eq(2)

        expect(a_class2[:kind]).to eq(:class)
        expect(a_class2[:line]).to eql(6)
        expect(a_class2[:fields].compact.size).to eq(2)
        expect(a_class2[:fields].fetch(:type)).to eq(:Int32)
        expect(a_class2[:fields].fetch(:ancestors)).to eq(%i[A Object BasicObject])
        expect(populated_blocks(a_class2).keys).to contain_exactly(:constant_path, :body)
        expect(a_class2[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(a_class2, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(6)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(a_class2[:blocks][:body][:reachable]).to be_nil
        expect(children(a_class2, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(6)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables, :body)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:A>")
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(scope_node[:blocks][:body][:reachable]).to be_nil
        expect(children(scope_node, :body).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(7)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:tag)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(tag_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node)).to be_empty

        expect(a_class[:kind]).to eq(:class)
        expect(a_class[:line]).to eql(9)
        expect(a_class[:fields].compact.size).to eq(1)
        expect(a_class[:fields].fetch(:ancestors)).to eq(%i[A Object BasicObject])
        expect(populated_blocks(a_class).keys).to contain_exactly(:constant_path, :body)
        expect(a_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(a_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(9)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(true)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(a_class, :body).size).to eq(1)

        expect(a_class_scope[:kind]).to eq(:scope)
        expect(a_class_scope[:line]).to eql(9)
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

        expect(tag_method[:kind]).to eq(:method_definition)
        expect(tag_method[:line]).to eql(10)
        expect(tag_method[:fields].compact.size).to eq(4)
        expect(tag_method[:fields].fetch(:name)).to eq(:tag)
        expect(tag_method[:fields].fetch(:kind)).to eq(:def)
        expect(tag_method[:fields].fetch(:forwarding)).to be(false)
        expect(tag_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(tag_method).keys).to contain_exactly(:receiver, :body)
        expect(tag_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(tag_method, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(10)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(tag_method[:blocks][:body][:reachable]).to be_nil
        expect(children(tag_method, :body).size).to eq(1)

        expect(tag_method_scope[:kind]).to eq(:scope)
        expect(tag_method_scope[:line]).to eql(10)
        expect(tag_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(tag_method_scope).keys).to contain_exactly(:variables, :body)
        expect(tag_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(tag_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:A>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(tag_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(tag_method_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(10)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with a call in the singleton class body of a class of a method of Class" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Module < Object
        end
        class Class < Module
        end
        class Class
          def mark(x) = x
        end
        class A
          class << self
            def mark(x) = false
            result = mark(7)
          end
        end
      RUBY

      let(:class_class) { statements.fetch(4) }
      let(:class_class_scope) { children(class_class, :body).fetch(0) }
      let(:mark_method) { children(class_class_scope, :body).fetch(0) }
      let(:mark_method_scope) { children(mark_method, :body).fetch(0) }
      let(:return_value) { children(mark_method_scope, :variables).fetch(2) }
      let(:x_definition) { children(mark_method_scope, :variables).fetch(1) }
      let(:a_class) { statements.fetch(5) }
      let(:a_class_scope) { children(a_class, :body).fetch(0) }
      let(:self_definition2) { children(a_class_scope, :variables).fetch(0) }
      let(:singleton_class_node) { children(a_class_scope, :body).fetch(0) }
      let(:singleton_class_scope) { children(singleton_class_node, :body).fetch(0) }
      let(:mark_method2) { children(singleton_class_scope, :body).fetch(0) }
      let(:mark_method2_scope) { children(mark_method2, :body).fetch(0) }
      let(:return_value2) { children(mark_method2_scope, :variables).fetch(2) }
      let(:x_definition2) { children(mark_method2_scope, :variables).fetch(1) }
      let(:result_definition) { children(singleton_class_scope, :variables).fetch(1) }
      let(:module_class) { statements.fetch(2) }
      let(:class_class2) { statements.fetch(3) }
      let(:write_result) { children(singleton_class_scope, :body).fetch(1) }
      let(:constant_read_node) { children(module_class, :constant_path).fetch(0) }
      let(:scope_node) { children(module_class, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node2) { children(class_class2, :constant_path).fetch(0) }
      let(:scope_node2) { children(class_class2, :body).fetch(0) }
      let(:variable_definition_node2) { children(scope_node2, :variables).fetch(0) }
      let(:constant_read_node3) { children(class_class, :constant_path).fetch(0) }
      let(:variable_definition_node3) { children(class_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(mark_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(mark_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(mark_method_scope, :body).fetch(0) }
      let(:constant_read_node4) { children(a_class, :constant_path).fetch(0) }
      let(:local_variable_read_node2) { children(singleton_class_node, :expression).fetch(0) }
      let(:variable_definition_node5) { children(singleton_class_scope, :variables).fetch(0) }
      let(:parameter_node2) { children(mark_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node6) { children(mark_method2_scope, :variables).fetch(0) }
      let(:false_kind_node) { children(mark_method2_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_result, :target).fetch(0) }
      let(:call_node) { children(write_result, :value).fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.drop(2).size).to eq(4)

        expect(module_class[:kind]).to eq(:class)
        expect(module_class[:line]).to eql(6)
        expect(module_class[:fields].compact.size).to eq(2)
        expect(module_class[:fields].fetch(:type)).to eq(:nil)
        expect(module_class[:fields].fetch(:ancestors)).to eq(%i[Module Object BasicObject])
        expect(populated_blocks(module_class).keys).to contain_exactly(:constant_path, :body)
        expect(module_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(module_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(6)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Module)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(module_class[:blocks][:body][:reachable]).to be_nil
        expect(children(module_class, :body).size).to eq(1)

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
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Module>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(class_class2[:kind]).to eq(:class)
        expect(class_class2[:line]).to eql(8)
        expect(class_class2[:fields].compact.size).to eq(2)
        expect(class_class2[:fields].fetch(:type)).to eq(:nil)
        expect(class_class2[:fields].fetch(:ancestors)).to eq(%i[Class Module Object BasicObject])
        expect(populated_blocks(class_class2).keys).to contain_exactly(:constant_path, :body)
        expect(class_class2[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(class_class2, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(8)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Class)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(class_class2[:blocks][:body][:reachable]).to be_nil
        expect(children(class_class2, :body).size).to eq(1)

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
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:Class>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(class_class[:kind]).to eq(:class)
        expect(class_class[:line]).to eql(10)
        expect(class_class[:fields].compact.size).to eq(1)
        expect(class_class[:fields].fetch(:ancestors)).to eq(%i[Class Module Object BasicObject])
        expect(populated_blocks(class_class).keys).to contain_exactly(:constant_path, :body)
        expect(class_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(class_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(10)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:Class)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(children(class_class, :body).size).to eq(1)

        expect(class_class_scope[:kind]).to eq(:scope)
        expect(class_class_scope[:line]).to eql(10)
        expect(class_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(class_class_scope).keys).to contain_exactly(:variables, :body)
        expect(class_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(class_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:Class>")
        expect(populated_blocks(variable_definition_node3)).to be_empty
        expect(children(class_class_scope, :body).size).to eq(1)

        expect(mark_method[:kind]).to eq(:method_definition)
        expect(mark_method[:line]).to eql(11)
        expect(mark_method[:fields].compact.size).to eq(4)
        expect(mark_method[:fields].fetch(:name)).to eq(:mark)
        expect(mark_method[:fields].fetch(:kind)).to eq(:def)
        expect(mark_method[:fields].fetch(:forwarding)).to be(false)
        expect(mark_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(mark_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(mark_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(mark_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(11)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(mark_method[:blocks][:body][:reachable]).to be_nil
        expect(children(mark_method, :body).size).to eq(1)

        expect(mark_method_scope[:kind]).to eq(:scope)
        expect(mark_method_scope[:line]).to eql(11)
        expect(mark_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(mark_method_scope).keys).to contain_exactly(:variables, :body)
        expect(mark_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(mark_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:#<Class:A>>")
        expect(populated_blocks(variable_definition_node4)).to be_empty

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
        expect(mark_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(mark_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(11)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(a_class[:kind]).to eq(:class)
        expect(a_class[:line]).to eql(13)
        expect(a_class[:fields].compact.size).to eq(2)
        expect(a_class[:fields].fetch(:type)).to eq(:Int32)
        expect(a_class[:fields].fetch(:ancestors)).to eq(%i[A Object BasicObject])
        expect(populated_blocks(a_class).keys).to contain_exactly(:constant_path, :body)
        expect(a_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(a_class, :constant_path).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(13)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(children(a_class, :body).size).to eq(1)

        expect(a_class_scope[:kind]).to eq(:scope)
        expect(a_class_scope[:line]).to eql(13)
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
        expect(singleton_class_node[:line]).to eql(14)
        expect(singleton_class_node[:fields]).to eq(type: :Int32)
        expect(populated_blocks(singleton_class_node).keys).to contain_exactly(:expression, :body)
        expect(singleton_class_node[:blocks][:expression][:reachable]).to be_nil
        expect(children(singleton_class_node, :expression).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(14)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(children(singleton_class_node, :body).size).to eq(1)

        expect(singleton_class_scope[:kind]).to eq(:scope)
        expect(singleton_class_scope[:line]).to eql(14)
        expect(singleton_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(singleton_class_scope).keys).to contain_exactly(:variables, :body)
        expect(singleton_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(singleton_class_scope, :variables).size).to eq(2)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:#<Class:A>>")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(result_definition[:kind]).to eq(:variable_definition)
        expect(result_definition[:line]).to be_nil
        expect(result_definition[:fields].compact.size).to eq(2)
        expect(result_definition[:fields].fetch(:name)).to eq(:result)
        expect(result_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(result_definition)).to be_empty
        expect(children(singleton_class_scope, :body).size).to eq(2)

        expect(mark_method2[:kind]).to eq(:method_definition)
        expect(mark_method2[:line]).to eql(15)
        expect(mark_method2[:fields].compact.size).to eq(4)
        expect(mark_method2[:fields].fetch(:name)).to eq(:mark)
        expect(mark_method2[:fields].fetch(:kind)).to eq(:def)
        expect(mark_method2[:fields].fetch(:forwarding)).to be(false)
        expect(mark_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(mark_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(mark_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(mark_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(15)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(mark_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(mark_method2, :body).size).to eq(1)

        expect(mark_method2_scope[:kind]).to eq(:scope)
        expect(mark_method2_scope[:line]).to eql(15)
        expect(mark_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(mark_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(mark_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(mark_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(1)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(1)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact).to be_empty
        expect(populated_blocks(return_value2)).to be_empty
        expect(mark_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(mark_method2_scope, :body).size).to eq(1)

        expect(false_kind_node[:kind]).to eq(false_kind)
        expect(false_kind_node[:line]).to eql(15)
        expect(false_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(false_kind_node)).to be_empty

        expect(write_result[:kind]).to eq(:write)
        expect(write_result[:line]).to eql(16)
        expect(write_result[:fields].compact).to be_empty
        expect(populated_blocks(write_result).keys).to contain_exactly(:target, :value)
        expect(write_result[:blocks][:target][:reachable]).to be_nil
        expect(children(write_result, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(16)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(result_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_result, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(16)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:mark)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(mark_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:arguments)
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(16)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(16)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(7)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with calls in the singleton class bodies of a module and of a class with a superclass" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Module < Object
        end
        class Class < Module
        end
        class Module
          def self.tag = 1
        end
        class Class
          def self.tag = 1.5
        end
        module M
        end
        class Parent
        end
        class Child < Parent
        end
        class << M
          tag
        end
        class << Child
          tag
        end
      RUBY

      let(:module_class) { statements.fetch(4) }
      let(:module_class_scope) { children(module_class, :body).fetch(0) }
      let(:tag_method) { children(module_class_scope, :body).fetch(0) }
      let(:tag_method_scope) { children(tag_method, :body).fetch(0) }
      let(:return_value) { children(tag_method_scope, :variables).fetch(1) }
      let(:self_definition2) { children(module_class_scope, :variables).fetch(0) }
      let(:class_class) { statements.fetch(5) }
      let(:class_class_scope) { children(class_class, :body).fetch(0) }
      let(:tag_method2) { children(class_class_scope, :body).fetch(0) }
      let(:tag_method2_scope) { children(tag_method2, :body).fetch(0) }
      let(:return_value2) { children(tag_method2_scope, :variables).fetch(1) }
      let(:self_definition3) { children(class_class_scope, :variables).fetch(0) }
      let(:module_class2) { statements.fetch(2) }
      let(:class_class2) { statements.fetch(3) }
      let(:m_module) { statements.fetch(6) }
      let(:parent_class) { statements.fetch(7) }
      let(:child_class) { statements.fetch(8) }
      let(:singleton_class_node) { statements.fetch(9) }
      let(:singleton_class_node2) { statements.fetch(10) }
      let(:constant_read_node) { children(module_class2, :constant_path).fetch(0) }
      let(:scope_node) { children(module_class2, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node2) { children(class_class2, :constant_path).fetch(0) }
      let(:scope_node2) { children(class_class2, :body).fetch(0) }
      let(:variable_definition_node2) { children(scope_node2, :variables).fetch(0) }
      let(:constant_read_node3) { children(module_class, :constant_path).fetch(0) }
      let(:local_variable_read_node) { children(tag_method, :receiver).fetch(0) }
      let(:variable_definition_node3) { children(tag_method_scope, :variables).fetch(0) }
      let(:integer_node) { children(tag_method_scope, :body).fetch(0) }
      let(:constant_read_node4) { children(class_class, :constant_path).fetch(0) }
      let(:local_variable_read_node2) { children(tag_method2, :receiver).fetch(0) }
      let(:variable_definition_node4) { children(tag_method2_scope, :variables).fetch(0) }
      let(:float_node) { children(tag_method2_scope, :body).fetch(0) }
      let(:constant_read_node5) { children(m_module, :constant_path).fetch(0) }
      let(:scope_node3) { children(m_module, :body).fetch(0) }
      let(:variable_definition_node5) { children(scope_node3, :variables).fetch(0) }
      let(:constant_read_node6) { children(parent_class, :constant_path).fetch(0) }
      let(:scope_node4) { children(parent_class, :body).fetch(0) }
      let(:variable_definition_node6) { children(scope_node4, :variables).fetch(0) }
      let(:constant_read_node7) { children(child_class, :constant_path).fetch(0) }
      let(:scope_node5) { children(child_class, :body).fetch(0) }
      let(:variable_definition_node7) { children(scope_node5, :variables).fetch(0) }
      let(:constant_read_node8) { children(singleton_class_node, :expression).fetch(0) }
      let(:scope_node6) { children(singleton_class_node, :body).fetch(0) }
      let(:variable_definition_node8) { children(scope_node6, :variables).fetch(0) }
      let(:call_node) { children(scope_node6, :body).fetch(0) }
      let(:constant_read_node9) { children(singleton_class_node2, :expression).fetch(0) }
      let(:scope_node7) { children(singleton_class_node2, :body).fetch(0) }
      let(:variable_definition_node9) { children(scope_node7, :variables).fetch(0) }
      let(:call_node2) { children(scope_node7, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.drop(2).size).to eq(9)

        expect(module_class2[:kind]).to eq(:class)
        expect(module_class2[:line]).to eql(6)
        expect(module_class2[:fields].compact.size).to eq(2)
        expect(module_class2[:fields].fetch(:type)).to eq(:nil)
        expect(module_class2[:fields].fetch(:ancestors)).to eq(%i[Module Object BasicObject])
        expect(populated_blocks(module_class2).keys).to contain_exactly(:constant_path, :body)
        expect(module_class2[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(module_class2, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(6)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Module)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(module_class2[:blocks][:body][:reachable]).to be_nil
        expect(children(module_class2, :body).size).to eq(1)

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
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Module>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(class_class2[:kind]).to eq(:class)
        expect(class_class2[:line]).to eql(8)
        expect(class_class2[:fields].compact.size).to eq(2)
        expect(class_class2[:fields].fetch(:type)).to eq(:nil)
        expect(class_class2[:fields].fetch(:ancestors)).to eq(%i[Class Module Object BasicObject])
        expect(populated_blocks(class_class2).keys).to contain_exactly(:constant_path, :body)
        expect(class_class2[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(class_class2, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(8)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Class)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(class_class2[:blocks][:body][:reachable]).to be_nil
        expect(children(class_class2, :body).size).to eq(1)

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
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:Class>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(module_class[:kind]).to eq(:class)
        expect(module_class[:line]).to eql(10)
        expect(module_class[:fields].compact.size).to eq(1)
        expect(module_class[:fields].fetch(:ancestors)).to eq(%i[Module Object BasicObject])
        expect(populated_blocks(module_class).keys).to contain_exactly(:constant_path, :body)
        expect(module_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(module_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(10)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:Module)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(children(module_class, :body).size).to eq(1)

        expect(module_class_scope[:kind]).to eq(:scope)
        expect(module_class_scope[:line]).to eql(10)
        expect(module_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(module_class_scope).keys).to contain_exactly(:variables, :body)
        expect(module_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(module_class_scope, :variables).size).to eq(1)

        expect(self_definition2[:kind]).to eq(:variable_definition)
        expect(self_definition2[:line]).to be_nil
        expect(self_definition2[:fields].compact.size).to eq(2)
        expect(self_definition2[:fields].fetch(:name)).to eq(:self)
        expect(self_definition2[:fields].fetch(:type)).to eq(:"#<Class:Module>")
        expect(populated_blocks(self_definition2)).to be_empty
        expect(children(module_class_scope, :body).size).to eq(1)

        expect(tag_method[:kind]).to eq(:method_definition)
        expect(tag_method[:line]).to eql(11)
        expect(tag_method[:fields].compact.size).to eq(4)
        expect(tag_method[:fields].fetch(:name)).to eq(:tag)
        expect(tag_method[:fields].fetch(:kind)).to eq(:def)
        expect(tag_method[:fields].fetch(:forwarding)).to be(false)
        expect(tag_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(tag_method).keys).to contain_exactly(:receiver, :body)
        expect(tag_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(tag_method, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(11)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(tag_method[:blocks][:body][:reachable]).to be_nil
        expect(children(tag_method, :body).size).to eq(1)

        expect(tag_method_scope[:kind]).to eq(:scope)
        expect(tag_method_scope[:line]).to eql(11)
        expect(tag_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(tag_method_scope).keys).to contain_exactly(:variables, :body)
        expect(tag_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(tag_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:#<Class:M>>")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(tag_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(tag_method_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(11)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(class_class[:kind]).to eq(:class)
        expect(class_class[:line]).to eql(13)
        expect(class_class[:fields].compact.size).to eq(1)
        expect(class_class[:fields].fetch(:ancestors)).to eq(%i[Class Module Object BasicObject])
        expect(populated_blocks(class_class).keys).to contain_exactly(:constant_path, :body)
        expect(class_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(class_class, :constant_path).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(13)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:Class)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(children(class_class, :body).size).to eq(1)

        expect(class_class_scope[:kind]).to eq(:scope)
        expect(class_class_scope[:line]).to eql(13)
        expect(class_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(class_class_scope).keys).to contain_exactly(:variables, :body)
        expect(class_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(class_class_scope, :variables).size).to eq(1)

        expect(self_definition3[:kind]).to eq(:variable_definition)
        expect(self_definition3[:line]).to be_nil
        expect(self_definition3[:fields].compact.size).to eq(2)
        expect(self_definition3[:fields].fetch(:name)).to eq(:self)
        expect(self_definition3[:fields].fetch(:type)).to eq(:"#<Class:Class>")
        expect(populated_blocks(self_definition3)).to be_empty
        expect(children(class_class_scope, :body).size).to eq(1)

        expect(tag_method2[:kind]).to eq(:method_definition)
        expect(tag_method2[:line]).to eql(14)
        expect(tag_method2[:fields].compact.size).to eq(4)
        expect(tag_method2[:fields].fetch(:name)).to eq(:tag)
        expect(tag_method2[:fields].fetch(:kind)).to eq(:def)
        expect(tag_method2[:fields].fetch(:forwarding)).to be(false)
        expect(tag_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(tag_method2).keys).to contain_exactly(:receiver, :body)
        expect(tag_method2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(tag_method2, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(14)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(tag_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(tag_method2, :body).size).to eq(1)

        expect(tag_method2_scope[:kind]).to eq(:scope)
        expect(tag_method2_scope[:line]).to eql(14)
        expect(tag_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(tag_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(tag_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(tag_method2_scope, :variables).size).to eq(2)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:#<Class:Child>>")
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value2)).to be_empty
        expect(tag_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(tag_method2_scope, :body).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(14)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(m_module[:kind]).to eq(:module)
        expect(m_module[:line]).to eql(16)
        expect(m_module[:fields]).to eq(type: :nil)
        expect(populated_blocks(m_module).keys).to contain_exactly(:constant_path, :body)
        expect(m_module[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(m_module, :constant_path).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(16)
        expect(constant_read_node5[:fields].compact.size).to eq(2)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:M)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node5)).to be_empty
        expect(m_module[:blocks][:body][:reachable]).to be_nil
        expect(children(m_module, :body).size).to eq(1)

        expect(scope_node3[:kind]).to eq(:scope)
        expect(scope_node3[:line]).to eql(16)
        expect(scope_node3[:fields].compact).to be_empty
        expect(populated_blocks(scope_node3).keys).to contain_exactly(:variables)
        expect(scope_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node3, :variables).size).to eq(1)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:M>")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(parent_class[:kind]).to eq(:class)
        expect(parent_class[:line]).to eql(18)
        expect(parent_class[:fields].compact.size).to eq(2)
        expect(parent_class[:fields].fetch(:type)).to eq(:nil)
        expect(parent_class[:fields].fetch(:ancestors)).to eq(%i[Parent Object BasicObject])
        expect(populated_blocks(parent_class).keys).to contain_exactly(:constant_path, :body)
        expect(parent_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(parent_class, :constant_path).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(18)
        expect(constant_read_node6[:fields].compact.size).to eq(2)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:Parent)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node6)).to be_empty
        expect(parent_class[:blocks][:body][:reachable]).to be_nil
        expect(children(parent_class, :body).size).to eq(1)

        expect(scope_node4[:kind]).to eq(:scope)
        expect(scope_node4[:line]).to eql(18)
        expect(scope_node4[:fields].compact).to be_empty
        expect(populated_blocks(scope_node4).keys).to contain_exactly(:variables)
        expect(scope_node4[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node4, :variables).size).to eq(1)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"#<Class:Parent>")
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(child_class[:kind]).to eq(:class)
        expect(child_class[:line]).to eql(20)
        expect(child_class[:fields].compact.size).to eq(2)
        expect(child_class[:fields].fetch(:type)).to eq(:nil)
        expect(child_class[:fields].fetch(:ancestors)).to eq(%i[Child Parent Object BasicObject])
        expect(populated_blocks(child_class).keys).to contain_exactly(:constant_path, :body)
        expect(child_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(child_class, :constant_path).size).to eq(1)

        expect(constant_read_node7[:kind]).to eq(:constant_read)
        expect(constant_read_node7[:line]).to eql(20)
        expect(constant_read_node7[:fields].compact.size).to eq(2)
        expect(constant_read_node7[:fields].fetch(:name)).to eq(:Child)
        expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node7)).to be_empty
        expect(child_class[:blocks][:body][:reachable]).to be_nil
        expect(children(child_class, :body).size).to eq(1)

        expect(scope_node5[:kind]).to eq(:scope)
        expect(scope_node5[:line]).to eql(20)
        expect(scope_node5[:fields].compact).to be_empty
        expect(populated_blocks(scope_node5).keys).to contain_exactly(:variables)
        expect(scope_node5[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node5, :variables).size).to eq(1)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"#<Class:Child>")
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(singleton_class_node[:kind]).to eq(:singleton_class)
        expect(singleton_class_node[:line]).to eql(22)
        expect(singleton_class_node[:fields]).to eq(type: :Int32)
        expect(populated_blocks(singleton_class_node).keys).to contain_exactly(:expression, :body)
        expect(singleton_class_node[:blocks][:expression][:reachable]).to be_nil
        expect(children(singleton_class_node, :expression).size).to eq(1)

        expect(constant_read_node8[:kind]).to eq(:constant_read)
        expect(constant_read_node8[:line]).to eql(22)
        expect(constant_read_node8[:fields].compact.size).to eq(2)
        expect(constant_read_node8[:fields].fetch(:name)).to eq(:M)
        expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node8)).to be_empty
        expect(singleton_class_node[:blocks][:body][:reachable]).to be_nil
        expect(children(singleton_class_node, :body).size).to eq(1)

        expect(scope_node6[:kind]).to eq(:scope)
        expect(scope_node6[:line]).to eql(22)
        expect(scope_node6[:fields].compact).to be_empty
        expect(populated_blocks(scope_node6).keys).to contain_exactly(:variables, :body)
        expect(scope_node6[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node6, :variables).size).to eq(1)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:"#<Class:#<Class:M>>")
        expect(populated_blocks(variable_definition_node8)).to be_empty
        expect(scope_node6[:blocks][:body][:reachable]).to be_nil
        expect(children(scope_node6, :body).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(23)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:tag)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(tag_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node)).to be_empty

        expect(singleton_class_node2[:kind]).to eq(:singleton_class)
        expect(singleton_class_node2[:line]).to eql(25)
        expect(singleton_class_node2[:fields]).to eq(type: :Float)
        expect(populated_blocks(singleton_class_node2).keys).to contain_exactly(:expression, :body)
        expect(singleton_class_node2[:blocks][:expression][:reachable]).to be_nil
        expect(children(singleton_class_node2, :expression).size).to eq(1)

        expect(constant_read_node9[:kind]).to eq(:constant_read)
        expect(constant_read_node9[:line]).to eql(25)
        expect(constant_read_node9[:fields].compact.size).to eq(2)
        expect(constant_read_node9[:fields].fetch(:name)).to eq(:Child)
        expect(constant_read_node9[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node9)).to be_empty
        expect(singleton_class_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(singleton_class_node2, :body).size).to eq(1)

        expect(scope_node7[:kind]).to eq(:scope)
        expect(scope_node7[:line]).to eql(25)
        expect(scope_node7[:fields].compact).to be_empty
        expect(populated_blocks(scope_node7).keys).to contain_exactly(:variables, :body)
        expect(scope_node7[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node7, :variables).size).to eq(1)

        expect(variable_definition_node9[:kind]).to eq(:variable_definition)
        expect(variable_definition_node9[:line]).to be_nil
        expect(variable_definition_node9[:fields].compact.size).to eq(2)
        expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node9[:fields].fetch(:type)).to eq(:"#<Class:#<Class:Child>>")
        expect(populated_blocks(variable_definition_node9)).to be_empty
        expect(scope_node7[:blocks][:body][:reachable]).to be_nil
        expect(children(scope_node7, :body).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(26)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:tag)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(tag_method2.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(call_node2)).to be_empty
      end
    end

    context "with calls of a method that omit, pass and pass nil to a parameter with a default value" do
      let(:source) { <<~RUBY }
        #{prelude}
        def h(x, y = x) = y
        a = h(1)
        b = h(1, 2.0)
        c = h(1, nil)
      RUBY

      let(:h_method) { statements.fetch(2) }
      let(:h_method_scope) { children(h_method, :body).fetch(0) }
      let(:return_value) { children(h_method_scope, :variables).fetch(3) }
      let(:x_definition) { children(h_method_scope, :variables).fetch(1) }
      let(:y_definition) { children(h_method_scope, :variables).fetch(2) }
      let(:h_method2) { statements.fetch(3) }
      let(:h_method2_scope) { children(h_method2, :body).fetch(0) }
      let(:return_value2) { children(h_method2_scope, :variables).fetch(3) }
      let(:x_definition2) { children(h_method2_scope, :variables).fetch(1) }
      let(:y_definition2) { children(h_method2_scope, :variables).fetch(2) }
      let(:h_method3) { statements.fetch(4) }
      let(:h_method3_scope) { children(h_method3, :body).fetch(0) }
      let(:return_value3) { children(h_method3_scope, :variables).fetch(3) }
      let(:x_definition3) { children(h_method3_scope, :variables).fetch(1) }
      let(:y_definition3) { children(h_method3_scope, :variables).fetch(2) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:b_definition) { variable_definitions.fetch(2) }
      let(:c_definition) { variable_definitions.fetch(3) }
      let(:write_a) { statements.fetch(5) }
      let(:write_b) { statements.fetch(6) }
      let(:h_call) { children(write_b, :value).fetch(0) }
      let(:write_c) { statements.fetch(7) }
      let(:h_call2) { children(write_c, :value).fetch(0) }
      let(:parameter_node) { children(h_method, :positional_parameters).fetch(0) }
      let(:parameter_node2) { children(h_method, :positional_parameters).fetch(1) }
      let(:local_variable_read_node) { children(parameter_node2, :value).fetch(0) }
      let(:variable_definition_node) { children(h_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(h_method_scope, :body).fetch(0) }
      let(:parameter_node3) { children(h_method2, :positional_parameters).fetch(0) }
      let(:parameter_node4) { children(h_method2, :positional_parameters).fetch(1) }
      let(:local_variable_read_node3) { children(parameter_node4, :value).fetch(0) }
      let(:variable_definition_node2) { children(h_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node4) { children(h_method2_scope, :body).fetch(0) }
      let(:parameter_node5) { children(h_method3, :positional_parameters).fetch(0) }
      let(:parameter_node6) { children(h_method3, :positional_parameters).fetch(1) }
      let(:local_variable_read_node5) { children(parameter_node6, :value).fetch(0) }
      let(:variable_definition_node3) { children(h_method3_scope, :variables).fetch(0) }
      let(:local_variable_read_node6) { children(h_method3_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:call_node) { children(write_a, :value).fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_b, :target).fetch(0) }
      let(:argument_node2) { children(h_call, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }
      let(:argument_node3) { children(h_call, :arguments).fetch(1) }
      let(:float_node) { children(argument_node3, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_c, :target).fetch(0) }
      let(:argument_node4) { children(h_call2, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node4, :value).fetch(0) }
      let(:argument_node5) { children(h_call2, :arguments).fetch(1) }
      let(:nil_node) { children(argument_node5, :value).fetch(0) }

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
        expect(c_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(c_definition)).to be_empty
        expect(statements.drop(2).size).to eq(6)

        expect(h_method[:kind]).to eq(:method_definition)
        expect(h_method[:line]).to eql(6)
        expect(h_method[:fields].compact.size).to eq(4)
        expect(h_method[:fields].fetch(:name)).to eq(:h)
        expect(h_method[:fields].fetch(:kind)).to eq(:def)
        expect(h_method[:fields].fetch(:forwarding)).to be(false)
        expect(h_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(h_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(h_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(h_method, :positional_parameters).size).to eq(2)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(6)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(parameter_node2).keys).to contain_exactly(:value)
        expect(parameter_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node2, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(children(h_method, :body).size).to eq(1)

        expect(h_method_scope[:kind]).to eq(:scope)
        expect(h_method_scope[:line]).to eql(6)
        expect(h_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(h_method_scope).keys).to contain_exactly(:variables, :body)
        expect(h_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(h_method_scope, :variables).size).to eq(4)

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
        expect(h_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(h_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(6)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(h_method2[:kind]).to eq(:method_definition)
        expect(h_method2[:line]).to eql(6)
        expect(h_method2[:fields].compact.size).to eq(4)
        expect(h_method2[:fields].fetch(:name)).to eq(:h)
        expect(h_method2[:fields].fetch(:kind)).to eq(:def)
        expect(h_method2[:fields].fetch(:forwarding)).to be(false)
        expect(h_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(h_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(h_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(h_method2, :positional_parameters).size).to eq(2)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(6)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(6)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(y_definition2.fetch(:id))
        expect(populated_blocks(parameter_node4).keys).to contain_exactly(:value)
        expect(parameter_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node4, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(6)
        expect(local_variable_read_node3[:fields].compact.size).to eq(1)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(children(h_method2, :body).size).to eq(1)

        expect(h_method2_scope[:kind]).to eq(:scope)
        expect(h_method2_scope[:line]).to eql(6)
        expect(h_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(h_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(h_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(h_method2_scope, :variables).size).to eq(4)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(2)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(x_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(y_definition2[:kind]).to eq(:variable_definition)
        expect(y_definition2[:line]).to be_nil
        expect(y_definition2[:fields].compact.size).to eq(2)
        expect(y_definition2[:fields].fetch(:name)).to eq(:y)
        expect(y_definition2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(y_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value2)).to be_empty
        expect(h_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(h_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(6)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(y_definition2.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(h_method3[:kind]).to eq(:method_definition)
        expect(h_method3[:line]).to eql(6)
        expect(h_method3[:fields].compact.size).to eq(4)
        expect(h_method3[:fields].fetch(:name)).to eq(:h)
        expect(h_method3[:fields].fetch(:kind)).to eq(:def)
        expect(h_method3[:fields].fetch(:forwarding)).to be(false)
        expect(h_method3[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(h_method3).keys).to contain_exactly(:positional_parameters, :body)
        expect(h_method3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(h_method3, :positional_parameters).size).to eq(2)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(6)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(x_definition3.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to eql(6)
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(y_definition3.fetch(:id))
        expect(populated_blocks(parameter_node6).keys).to contain_exactly(:value)
        expect(parameter_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node6, :value).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(6)
        expect(local_variable_read_node5[:fields].compact.size).to eq(1)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(x_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(children(h_method3, :body).size).to eq(1)

        expect(h_method3_scope[:kind]).to eq(:scope)
        expect(h_method3_scope[:line]).to eql(6)
        expect(h_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(h_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(h_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(h_method3_scope, :variables).size).to eq(4)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(x_definition3[:kind]).to eq(:variable_definition)
        expect(x_definition3[:line]).to be_nil
        expect(x_definition3[:fields].compact.size).to eq(2)
        expect(x_definition3[:fields].fetch(:name)).to eq(:x)
        expect(x_definition3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition3)).to be_empty

        expect(y_definition3[:kind]).to eq(:variable_definition)
        expect(y_definition3[:line]).to be_nil
        expect(y_definition3[:fields].compact.size).to eq(2)
        expect(y_definition3[:fields].fetch(:name)).to eq(:y)
        expect(y_definition3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(y_definition3)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value3)).to be_empty
        expect(h_method3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(h_method3_scope, :body).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(6)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(y_definition3.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node6)).to be_empty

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
        expect(children(write_a, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(7)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:h)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(h_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:arguments)
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(7)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(7)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(8)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(8)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_b, :value).size).to eq(1)

        expect(h_call[:kind]).to eq(:call)
        expect(h_call[:line]).to eql(8)
        expect(h_call[:fields].compact.size).to eq(6)
        expect(h_call[:fields].fetch(:name)).to eq(:h)
        expect(h_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(h_call[:fields].fetch(:forwarding)).to be(false)
        expect(h_call[:fields].fetch(:attribute_write)).to be(false)
        expect(h_call[:fields].fetch(:callee)).to eql(h_method2.fetch(:id))
        expect(h_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(h_call).keys).to contain_exactly(:arguments)
        expect(h_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(h_call, :arguments).size).to eq(2)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(8)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(8)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(8)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(y_definition2.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(8)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("2.0")
        expect(populated_blocks(float_node)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(9)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(9)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_c, :value).size).to eq(1)

        expect(h_call2[:kind]).to eq(:call)
        expect(h_call2[:line]).to eql(9)
        expect(h_call2[:fields].compact.size).to eq(6)
        expect(h_call2[:fields].fetch(:name)).to eq(:h)
        expect(h_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(h_call2[:fields].fetch(:forwarding)).to be(false)
        expect(h_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(h_call2[:fields].fetch(:callee)).to eql(h_method3.fetch(:id))
        expect(h_call2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(h_call2).keys).to contain_exactly(:arguments)
        expect(h_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(h_call2, :arguments).size).to eq(2)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(9)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(x_definition3.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(9)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(9)
        expect(argument_node5[:fields].compact.size).to eq(1)
        expect(argument_node5[:fields].fetch(:parameter)).to eql(y_definition3.fetch(:id))
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(9)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty
      end
    end

    context "with calls of a method with keyword parameters that pass the keywords in two orders and omit one" do
      let(:source) { <<~RUBY }
        #{prelude}
        def k(a:, b: a) = b
        x = k(b: 2.0, a: 1)
        y = k(a: 1, b: 3.0)
        z = k(a: 1)
      RUBY

      let(:k_method) { statements.fetch(2) }
      let(:k_method_scope) { children(k_method, :body).fetch(0) }
      let(:return_value) { children(k_method_scope, :variables).fetch(3) }
      let(:a_definition) { children(k_method_scope, :variables).fetch(1) }
      let(:b_definition) { children(k_method_scope, :variables).fetch(2) }
      let(:k_method2) { statements.fetch(3) }
      let(:k_method2_scope) { children(k_method2, :body).fetch(0) }
      let(:return_value2) { children(k_method2_scope, :variables).fetch(3) }
      let(:a_definition2) { children(k_method2_scope, :variables).fetch(1) }
      let(:b_definition2) { children(k_method2_scope, :variables).fetch(2) }
      let(:x_definition) { variable_definitions.fetch(1) }
      let(:y_definition) { variable_definitions.fetch(2) }
      let(:z_definition) { variable_definitions.fetch(3) }
      let(:write_x) { statements.fetch(4) }
      let(:k_call) { children(write_x, :value).fetch(0) }
      let(:write_y) { statements.fetch(5) }
      let(:k_call2) { children(write_y, :value).fetch(0) }
      let(:write_z) { statements.fetch(6) }
      let(:parameter_node) { children(k_method, :keyword_parameters).fetch(0) }
      let(:parameter_node2) { children(k_method, :keyword_parameters).fetch(1) }
      let(:local_variable_read_node) { children(parameter_node2, :value).fetch(0) }
      let(:variable_definition_node) { children(k_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(k_method_scope, :body).fetch(0) }
      let(:parameter_node3) { children(k_method2, :keyword_parameters).fetch(0) }
      let(:parameter_node4) { children(k_method2, :keyword_parameters).fetch(1) }
      let(:local_variable_read_node3) { children(parameter_node4, :value).fetch(0) }
      let(:variable_definition_node2) { children(k_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node4) { children(k_method2_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_x, :target).fetch(0) }
      let(:argument_node) { children(k_call, :arguments).fetch(0) }
      let(:float_node) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(k_call, :arguments).fetch(1) }
      let(:integer_node) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_y, :target).fetch(0) }
      let(:argument_node3) { children(k_call2, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node3, :value).fetch(0) }
      let(:argument_node4) { children(k_call2, :arguments).fetch(1) }
      let(:float_node2) { children(argument_node4, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_z, :target).fetch(0) }
      let(:call_node) { children(write_z, :value).fetch(0) }
      let(:argument_node5) { children(call_node, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node5, :value).fetch(0) }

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
        expect(statements.drop(2).size).to eq(5)

        expect(k_method[:kind]).to eq(:method_definition)
        expect(k_method[:line]).to eql(6)
        expect(k_method[:fields].compact.size).to eq(4)
        expect(k_method[:fields].fetch(:name)).to eq(:k)
        expect(k_method[:fields].fetch(:kind)).to eq(:def)
        expect(k_method[:fields].fetch(:forwarding)).to be(false)
        expect(k_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(k_method).keys).to contain_exactly(:keyword_parameters, :body)
        expect(k_method[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(k_method, :keyword_parameters).size).to eq(2)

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

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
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
        expect(populated_blocks(k_method2).keys).to contain_exactly(:keyword_parameters, :body)
        expect(k_method2[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(k_method2, :keyword_parameters).size).to eq(2)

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

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(6)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(a_definition2.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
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
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Object)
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

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value2)).to be_empty
        expect(k_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(k_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(6)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(b_definition2.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(7)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(7)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_x, :value).size).to eq(1)

        expect(k_call[:kind]).to eq(:call)
        expect(k_call[:line]).to eql(7)
        expect(k_call[:fields].compact.size).to eq(6)
        expect(k_call[:fields].fetch(:name)).to eq(:k)
        expect(k_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(k_call[:fields].fetch(:forwarding)).to be(false)
        expect(k_call[:fields].fetch(:attribute_write)).to be(false)
        expect(k_call[:fields].fetch(:callee)).to eql(k_method.fetch(:id))
        expect(k_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(k_call).keys).to contain_exactly(:arguments)
        expect(k_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(k_call, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(7)
        expect(argument_node[:fields].compact.size).to eq(2)
        expect(argument_node[:fields].fetch(:name)).to eq(:b)
        expect(argument_node[:fields].fetch(:parameter)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(7)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("2.0")
        expect(populated_blocks(float_node)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(7)
        expect(argument_node2[:fields].compact.size).to eq(2)
        expect(argument_node2[:fields].fetch(:name)).to eq(:a)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(7)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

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

        expect(k_call2[:kind]).to eq(:call)
        expect(k_call2[:line]).to eql(8)
        expect(k_call2[:fields].compact.size).to eq(6)
        expect(k_call2[:fields].fetch(:name)).to eq(:k)
        expect(k_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(k_call2[:fields].fetch(:forwarding)).to be(false)
        expect(k_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(k_call2[:fields].fetch(:callee)).to eql(k_method.fetch(:id))
        expect(k_call2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(k_call2).keys).to contain_exactly(:arguments)
        expect(k_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(k_call2, :arguments).size).to eq(2)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(8)
        expect(argument_node3[:fields].compact.size).to eq(2)
        expect(argument_node3[:fields].fetch(:name)).to eq(:a)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(8)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(8)
        expect(argument_node4[:fields].compact.size).to eq(2)
        expect(argument_node4[:fields].fetch(:name)).to eq(:b)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(float_node2[:kind]).to eq(:float)
        expect(float_node2[:line]).to eql(8)
        expect(float_node2[:fields].compact.size).to eq(1)
        expect(float_node2[:fields].fetch(:value)).to eq("3.0")
        expect(populated_blocks(float_node2)).to be_empty

        expect(write_z[:kind]).to eq(:write)
        expect(write_z[:line]).to eql(9)
        expect(write_z[:fields].compact).to be_empty
        expect(populated_blocks(write_z).keys).to contain_exactly(:target, :value)
        expect(write_z[:blocks][:target][:reachable]).to be_nil
        expect(children(write_z, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(9)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(z_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_z, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(9)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:k)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(k_method2.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:arguments)
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(9)
        expect(argument_node5[:fields].compact.size).to eq(2)
        expect(argument_node5[:fields].fetch(:name)).to eq(:a)
        expect(argument_node5[:fields].fetch(:parameter)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(9)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
      end
    end

    context "with a call of a method that forwards a positional and a keyword argument with ... after a parameter" do
      let(:source) { <<~RUBY }
        #{prelude}
        def g(a, b, k:) = b
        def f(a, ...) = g(a, ...)
        x = f(1, 2.0, k: true)
      RUBY

      let(:g_method) { statements.fetch(2) }
      let(:g_method_scope) { children(g_method, :body).fetch(0) }
      let(:return_value) { children(g_method_scope, :variables).fetch(4) }
      let(:a_definition) { children(g_method_scope, :variables).fetch(1) }
      let(:b_definition) { children(g_method_scope, :variables).fetch(2) }
      let(:k_definition) { children(g_method_scope, :variables).fetch(3) }
      let(:f_method) { statements.fetch(3) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:return_value2) { children(f_method_scope, :variables).fetch(2) }
      let(:a_definition2) { children(f_method_scope, :variables).fetch(1) }
      let(:return_value3) { children(f_method_scope, :variables).fetch(4) }
      let(:k_definition2) { children(f_method_scope, :variables).fetch(5) }
      let(:x_definition) { variable_definitions.fetch(1) }
      let(:g_call) { children(f_method_scope, :body).fetch(0) }
      let(:f_block_parameter) { children(f_method, :block_parameter).fetch(0) }
      let(:f_block_definition) { children(f_method_scope, :variables).fetch(3) }
      let(:f_block_argument) { children(g_call, :block).fetch(0) }
      let(:f_block_read) { children(f_block_argument, :expression).fetch(0) }
      let(:argument_node) { children(g_call, :arguments).fetch(0) }
      let(:argument_node2) { children(g_call, :arguments).fetch(1) }
      let(:argument_node3) { children(g_call, :arguments).fetch(2) }
      let(:write_x) { statements.fetch(4) }
      let(:f_call) { children(write_x, :value).fetch(0) }

      let(:g_method_block_names) { %i[positional_parameters keyword_parameters body] }
      let(:f_method_block_names) { %i[positional_parameters keyword_parameters block_parameter body] }
      let(:parameter_node) { children(g_method, :positional_parameters).fetch(0) }
      let(:parameter_node2) { children(g_method, :positional_parameters).fetch(1) }
      let(:parameter_node3) { children(g_method, :keyword_parameters).fetch(0) }
      let(:variable_definition_node) { children(g_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(g_method_scope, :body).fetch(0) }
      let(:parameter_node4) { children(f_method, :positional_parameters).fetch(0) }
      let(:parameter_node5) { children(f_method, :positional_parameters).fetch(1) }
      let(:parameter_node6) { children(f_method, :keyword_parameters).fetch(0) }
      let(:variable_definition_node2) { children(f_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(argument_node, :value).fetch(0) }
      let(:local_variable_read_node3) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_read_node4) { children(argument_node3, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_x, :target).fetch(0) }
      let(:argument_node4) { children(f_call, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node4, :value).fetch(0) }
      let(:argument_node5) { children(f_call, :arguments).fetch(1) }
      let(:float_node) { children(argument_node5, :value).fetch(0) }
      let(:argument_node6) { children(f_call, :arguments).fetch(2) }
      let(:true_kind_node) { children(argument_node6, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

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
        expect(statements.drop(2).size).to eq(3)

        expect(g_method[:kind]).to eq(:method_definition)
        expect(g_method[:line]).to eql(6)
        expect(g_method[:fields].compact.size).to eq(4)
        expect(g_method[:fields].fetch(:name)).to eq(:g)
        expect(g_method[:fields].fetch(:kind)).to eq(:def)
        expect(g_method[:fields].fetch(:forwarding)).to be(false)
        expect(g_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(g_method).keys).to contain_exactly(*g_method_block_names)
        expect(g_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(g_method, :positional_parameters).size).to eq(2)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(6)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(g_method[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(g_method, :keyword_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(6)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(children(g_method, :body).size).to eq(1)

        expect(g_method_scope[:kind]).to eq(:scope)
        expect(g_method_scope[:line]).to eql(6)
        expect(g_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(g_method_scope).keys).to contain_exactly(:variables, :body)
        expect(g_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(g_method_scope, :variables).size).to eq(5)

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

        expect(k_definition[:kind]).to eq(:variable_definition)
        expect(k_definition[:line]).to be_nil
        expect(k_definition[:fields].compact.size).to eq(2)
        expect(k_definition[:fields].fetch(:name)).to eq(:k)
        expect(k_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(k_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value)).to be_empty
        expect(g_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(g_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(f_method[:kind]).to eq(:method_definition)
        expect(f_method[:line]).to eql(7)
        expect(f_method[:fields].compact.size).to eq(4)
        expect(f_method[:fields].fetch(:name)).to eq(:f)
        expect(f_method[:fields].fetch(:kind)).to eq(:def)
        expect(f_method[:fields].fetch(:forwarding)).to be(true)
        expect(f_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(f_method).keys).to contain_exactly(*f_method_block_names)
        expect(f_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(f_method, :positional_parameters).size).to eq(2)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(7)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to be_nil
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(f_method[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(f_method, :keyword_parameters).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to be_nil
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(k_definition2.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(f_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(f_method, :block_parameter).size).to eq(1)

        expect(f_block_parameter[:kind]).to eq(:parameter)
        expect(f_block_parameter[:line]).to be_nil
        expect(f_block_parameter[:fields].compact.size).to eq(1)
        expect(f_block_parameter[:fields].fetch(:variable)).to eql(f_block_definition.fetch(:id))
        expect(populated_blocks(f_block_parameter)).to be_empty
        expect(children(f_method, :body).size).to eq(1)

        expect(f_method_scope[:kind]).to eq(:scope)
        expect(f_method_scope[:line]).to eql(7)
        expect(f_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method_scope).keys).to contain_exactly(:variables, :body)
        expect(f_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method_scope, :variables).size).to eq(6)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(a_definition2[:kind]).to eq(:variable_definition)
        expect(a_definition2[:line]).to be_nil
        expect(a_definition2[:fields].compact.size).to eq(2)
        expect(a_definition2[:fields].fetch(:name)).to eq(:a)
        expect(a_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value2)).to be_empty

        expect(f_block_definition[:kind]).to eq(:variable_definition)
        expect(f_block_definition[:line]).to be_nil
        expect(f_block_definition[:fields].compact.size).to eq(1)
        expect(f_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(f_block_definition)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value3)).to be_empty

        expect(k_definition2[:kind]).to eq(:variable_definition)
        expect(k_definition2[:line]).to be_nil
        expect(k_definition2[:fields].compact.size).to eq(2)
        expect(k_definition2[:fields].fetch(:name)).to eq(:k)
        expect(k_definition2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(k_definition2)).to be_empty
        expect(children(f_method_scope, :body).size).to eq(1)

        expect(g_call[:kind]).to eq(:call)
        expect(g_call[:line]).to eql(7)
        expect(g_call[:fields].compact.size).to eq(6)
        expect(g_call[:fields].fetch(:name)).to eq(:g)
        expect(g_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(g_call[:fields].fetch(:forwarding)).to be(true)
        expect(g_call[:fields].fetch(:attribute_write)).to be(false)
        expect(g_call[:fields].fetch(:callee)).to eql(g_method.fetch(:id))
        expect(g_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(g_call).keys).to contain_exactly(:arguments, :block)
        expect(children(g_call, :arguments).size).to eq(3)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(7)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(7)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(a_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(7)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(7)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(7)
        expect(argument_node3[:fields].compact.size).to eq(2)
        expect(argument_node3[:fields].fetch(:name)).to eq(:k)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(7)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(k_definition2.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(g_call[:blocks][:block][:reachable]).to be_nil
        expect(children(g_call, :block).size).to eq(1)

        expect(f_block_argument[:kind]).to eq(:block_argument)
        expect(f_block_argument[:line]).to eql(7)
        expect(f_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(f_block_argument).keys).to contain_exactly(:expression)
        expect(f_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(f_block_argument, :expression).size).to eq(1)

        expect(f_block_read[:kind]).to eq(:local_variable_read)
        expect(f_block_read[:line]).to eql(7)
        expect(f_block_read[:fields].compact.size).to eq(2)
        expect(f_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(f_block_read[:fields].fetch(:variable)).to eql(f_block_definition.fetch(:id))
        expect(populated_blocks(f_block_read)).to be_empty

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(8)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(8)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_x, :value).size).to eq(1)

        expect(f_call[:kind]).to eq(:call)
        expect(f_call[:line]).to eql(8)
        expect(f_call[:fields].compact.size).to eq(6)
        expect(f_call[:fields].fetch(:name)).to eq(:f)
        expect(f_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(f_call[:fields].fetch(:forwarding)).to be(false)
        expect(f_call[:fields].fetch(:attribute_write)).to be(false)
        expect(f_call[:fields].fetch(:callee)).to eql(f_method.fetch(:id))
        expect(f_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(f_call).keys).to contain_exactly(:arguments)
        expect(f_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(f_call, :arguments).size).to eq(3)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(8)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(8)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(8)
        expect(argument_node5[:fields].compact.size).to eq(1)
        expect(argument_node5[:fields].fetch(:parameter)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(8)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("2.0")
        expect(populated_blocks(float_node)).to be_empty

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(8)
        expect(argument_node6[:fields].compact.size).to eq(2)
        expect(argument_node6[:fields].fetch(:name)).to eq(:k)
        expect(argument_node6[:fields].fetch(:parameter)).to eql(k_definition2.fetch(:id))
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(8)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty
      end
    end

    context "with calls on an integer and a float argument of a method that forwards its arguments with ..." do
      let(:source) { <<~RUBY }
        #{prelude}
        def id(x) = x
        def fw(...) = id(...)
        a = fw(1)
        b = fw(1.0)
      RUBY

      let(:id_method) { statements.fetch(2) }
      let(:id_method_scope) { children(id_method, :body).fetch(0) }
      let(:return_value) { children(id_method_scope, :variables).fetch(2) }
      let(:x_definition) { children(id_method_scope, :variables).fetch(1) }
      let(:id_method2) { statements.fetch(3) }
      let(:id_method2_scope) { children(id_method2, :body).fetch(0) }
      let(:return_value2) { children(id_method2_scope, :variables).fetch(2) }
      let(:x_definition2) { children(id_method2_scope, :variables).fetch(1) }
      let(:fw_method) { statements.fetch(4) }
      let(:fw_method_scope) { children(fw_method, :body).fetch(0) }
      let(:return_value3) { children(fw_method_scope, :variables).fetch(1) }
      let(:return_value4) { children(fw_method_scope, :variables).fetch(3) }
      let(:fw_method2) { statements.fetch(5) }
      let(:fw_method2_scope) { children(fw_method2, :body).fetch(0) }
      let(:return_value5) { children(fw_method2_scope, :variables).fetch(1) }
      let(:return_value6) { children(fw_method2_scope, :variables).fetch(3) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:b_definition) { variable_definitions.fetch(2) }
      let(:id_call) { children(fw_method_scope, :body).fetch(0) }
      let(:fw_block_parameter) { children(fw_method, :block_parameter).fetch(0) }
      let(:fw_block_definition) { children(fw_method_scope, :variables).fetch(2) }
      let(:fw_block_argument) { children(id_call, :block).fetch(0) }
      let(:fw_block_read) { children(fw_block_argument, :expression).fetch(0) }
      let(:id_call2) { children(fw_method2_scope, :body).fetch(0) }
      let(:fw_method2_block_parameter) { children(fw_method2, :block_parameter).fetch(0) }
      let(:fw_method2_block_definition) { children(fw_method2_scope, :variables).fetch(2) }
      let(:fw_method2_block_argument) { children(id_call2, :block).fetch(0) }
      let(:fw_method2_block_read) { children(fw_method2_block_argument, :expression).fetch(0) }
      let(:write_a) { statements.fetch(6) }
      let(:write_b) { statements.fetch(7) }
      let(:parameter_node) { children(id_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node) { children(id_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(id_method_scope, :body).fetch(0) }
      let(:parameter_node2) { children(id_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(id_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(id_method2_scope, :body).fetch(0) }
      let(:parameter_node3) { children(fw_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(fw_method_scope, :variables).fetch(0) }
      let(:argument_node) { children(id_call, :arguments).fetch(0) }
      let(:local_variable_read_node3) { children(argument_node, :value).fetch(0) }
      let(:parameter_node4) { children(fw_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(fw_method2_scope, :variables).fetch(0) }
      let(:argument_node2) { children(id_call2, :arguments).fetch(0) }
      let(:local_variable_read_node4) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:call_node) { children(write_a, :value).fetch(0) }
      let(:argument_node3) { children(call_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node3, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_b, :target).fetch(0) }
      let(:call_node2) { children(write_b, :value).fetch(0) }
      let(:argument_node4) { children(call_node2, :arguments).fetch(0) }
      let(:float_node) { children(argument_node4, :value).fetch(0) }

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
        expect(b_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(b_definition)).to be_empty
        expect(statements.drop(2).size).to eq(6)

        expect(id_method[:kind]).to eq(:method_definition)
        expect(id_method[:line]).to eql(6)
        expect(id_method[:fields].compact.size).to eq(4)
        expect(id_method[:fields].fetch(:name)).to eq(:id)
        expect(id_method[:fields].fetch(:kind)).to eq(:def)
        expect(id_method[:fields].fetch(:forwarding)).to be(false)
        expect(id_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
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
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(id_method2[:kind]).to eq(:method_definition)
        expect(id_method2[:line]).to eql(6)
        expect(id_method2[:fields].compact.size).to eq(4)
        expect(id_method2[:fields].fetch(:name)).to eq(:id)
        expect(id_method2[:fields].fetch(:kind)).to eq(:def)
        expect(id_method2[:fields].fetch(:forwarding)).to be(false)
        expect(id_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(id_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(id_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(id_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(6)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(id_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(id_method2, :body).size).to eq(1)

        expect(id_method2_scope[:kind]).to eq(:scope)
        expect(id_method2_scope[:line]).to eql(6)
        expect(id_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(id_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(id_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(id_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(2)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(x_definition2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value2)).to be_empty
        expect(id_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(id_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(6)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(fw_method[:kind]).to eq(:method_definition)
        expect(fw_method[:line]).to eql(7)
        expect(fw_method[:fields].compact.size).to eq(4)
        expect(fw_method[:fields].fetch(:name)).to eq(:fw)
        expect(fw_method[:fields].fetch(:kind)).to eq(:def)
        expect(fw_method[:fields].fetch(:forwarding)).to be(true)
        expect(fw_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(fw_method).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(fw_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(fw_method, :positional_parameters).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to be_nil
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(fw_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(fw_method, :block_parameter).size).to eq(1)

        expect(fw_block_parameter[:kind]).to eq(:parameter)
        expect(fw_block_parameter[:line]).to be_nil
        expect(fw_block_parameter[:fields].compact.size).to eq(1)
        expect(fw_block_parameter[:fields].fetch(:variable)).to eql(fw_block_definition.fetch(:id))
        expect(populated_blocks(fw_block_parameter)).to be_empty
        expect(children(fw_method, :body).size).to eq(1)

        expect(fw_method_scope[:kind]).to eq(:scope)
        expect(fw_method_scope[:line]).to eql(7)
        expect(fw_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(fw_method_scope).keys).to contain_exactly(:variables, :body)
        expect(fw_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(fw_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty

        expect(fw_block_definition[:kind]).to eq(:variable_definition)
        expect(fw_block_definition[:line]).to be_nil
        expect(fw_block_definition[:fields].compact.size).to eq(1)
        expect(fw_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(fw_block_definition)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value4)).to be_empty
        expect(children(fw_method_scope, :body).size).to eq(1)

        expect(id_call[:kind]).to eq(:call)
        expect(id_call[:line]).to eql(7)
        expect(id_call[:fields].compact.size).to eq(6)
        expect(id_call[:fields].fetch(:name)).to eq(:id)
        expect(id_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(id_call[:fields].fetch(:forwarding)).to be(true)
        expect(id_call[:fields].fetch(:attribute_write)).to be(false)
        expect(id_call[:fields].fetch(:callee)).to eql(id_method.fetch(:id))
        expect(id_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(id_call).keys).to contain_exactly(:arguments, :block)
        expect(id_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(id_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(7)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(7)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(id_call[:blocks][:block][:reachable]).to be_nil
        expect(children(id_call, :block).size).to eq(1)

        expect(fw_block_argument[:kind]).to eq(:block_argument)
        expect(fw_block_argument[:line]).to eql(7)
        expect(fw_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(fw_block_argument).keys).to contain_exactly(:expression)
        expect(fw_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(fw_block_argument, :expression).size).to eq(1)

        expect(fw_block_read[:kind]).to eq(:local_variable_read)
        expect(fw_block_read[:line]).to eql(7)
        expect(fw_block_read[:fields].compact.size).to eq(2)
        expect(fw_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(fw_block_read[:fields].fetch(:variable)).to eql(fw_block_definition.fetch(:id))
        expect(populated_blocks(fw_block_read)).to be_empty

        expect(fw_method2[:kind]).to eq(:method_definition)
        expect(fw_method2[:line]).to eql(7)
        expect(fw_method2[:fields].compact.size).to eq(4)
        expect(fw_method2[:fields].fetch(:name)).to eq(:fw)
        expect(fw_method2[:fields].fetch(:kind)).to eq(:def)
        expect(fw_method2[:fields].fetch(:forwarding)).to be(true)
        expect(fw_method2[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(fw_method2).keys).to contain_exactly(:positional_parameters, :block_parameter, :body)
        expect(fw_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(fw_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to be_nil
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(fw_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(fw_method2, :block_parameter).size).to eq(1)

        expect(fw_method2_block_parameter[:kind]).to eq(:parameter)
        expect(fw_method2_block_parameter[:line]).to be_nil
        expect(fw_method2_block_parameter[:fields].compact.size).to eq(1)
        expect(fw_method2_block_parameter[:fields].fetch(:variable)).to eql(fw_method2_block_definition.fetch(:id))
        expect(populated_blocks(fw_method2_block_parameter)).to be_empty
        expect(children(fw_method2, :body).size).to eq(1)

        expect(fw_method2_scope[:kind]).to eq(:scope)
        expect(fw_method2_scope[:line]).to eql(7)
        expect(fw_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(fw_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(fw_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(fw_method2_scope, :variables).size).to eq(4)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value5)).to be_empty

        expect(fw_method2_block_definition[:kind]).to eq(:variable_definition)
        expect(fw_method2_block_definition[:line]).to be_nil
        expect(fw_method2_block_definition[:fields].compact.size).to eq(1)
        expect(fw_method2_block_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(fw_method2_block_definition)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value6)).to be_empty
        expect(children(fw_method2_scope, :body).size).to eq(1)

        expect(id_call2[:kind]).to eq(:call)
        expect(id_call2[:line]).to eql(7)
        expect(id_call2[:fields].compact.size).to eq(6)
        expect(id_call2[:fields].fetch(:name)).to eq(:id)
        expect(id_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(id_call2[:fields].fetch(:forwarding)).to be(true)
        expect(id_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(id_call2[:fields].fetch(:callee)).to eql(id_method2.fetch(:id))
        expect(id_call2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(id_call2).keys).to contain_exactly(:arguments, :block)
        expect(id_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(id_call2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(7)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(7)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(id_call2[:blocks][:block][:reachable]).to be_nil
        expect(children(id_call2, :block).size).to eq(1)

        expect(fw_method2_block_argument[:kind]).to eq(:block_argument)
        expect(fw_method2_block_argument[:line]).to eql(7)
        expect(fw_method2_block_argument[:fields].compact).to be_empty
        expect(populated_blocks(fw_method2_block_argument).keys).to contain_exactly(:expression)
        expect(fw_method2_block_argument[:blocks][:expression][:reachable]).to be_nil
        expect(children(fw_method2_block_argument, :expression).size).to eq(1)

        expect(fw_method2_block_read[:kind]).to eq(:local_variable_read)
        expect(fw_method2_block_read[:line]).to eql(7)
        expect(fw_method2_block_read[:fields].compact.size).to eq(2)
        expect(fw_method2_block_read[:fields].fetch(:type)).to eq(:nil)
        expect(fw_method2_block_read[:fields].fetch(:variable)).to eql(fw_method2_block_definition.fetch(:id))
        expect(populated_blocks(fw_method2_block_read)).to be_empty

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
        expect(children(write_a, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(8)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:fw)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(fw_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:arguments)
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(8)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(8)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(9)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(9)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_b, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(9)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:fw)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(fw_method2.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:arguments)
        expect(call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node2, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(9)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(9)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.0")
        expect(populated_blocks(float_node)).to be_empty
      end
    end

    context "with a call that passes a block to a method whose block parameter has no name" do
      let(:source) { <<~RUBY }
        #{prelude}def f(&) = 1
        x = f { 2.5 }
      RUBY

      let(:f_method) { statements.fetch(2) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:return_value) { children(f_method_scope, :variables).fetch(1) }
      let(:block_definition) { children(f_method_scope, :variables).fetch(2) }
      let(:x_definition) { variable_definitions.fetch(1) }

      it do
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(block_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32)
      end
    end

    context "with a method that yields in a default value and calls its block parameter" do
      let(:source) { <<~RUBY }
        #{prelude}class Proc
          def call(...) = Primitive.proc_call(...)
        end
        def f(x = yield, &b) = b.call
        y = f { 2.5 }
      RUBY

      let(:f_method_scope) { children(statements.fetch(3), :body).fetch(0) }
      let(:x_definition) { children(f_method_scope, :variables).fetch(1) }
      let(:b_definition) { children(f_method_scope, :variables).fetch(2) }
      let(:y_definition) { variable_definitions.fetch(1) }

      it do
        expect(x_definition[:fields].fetch(:type)).to eq(:Float)
        expect(b_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(y_definition[:fields].fetch(:type)).to eq(:Float)
      end
    end

    context "with a method that passes its block on with & to a method that yields" do
      let(:source) { <<~RUBY }
        #{prelude}def g = yield
        def f(&) = g(&)
        x = f { 2.5 }
      RUBY

      let(:g_method_scope) { children(statements.fetch(2), :body).fetch(0) }
      let(:g_block_definition) { children(g_method_scope, :variables).fetch(2) }
      let(:yield_node) { children(g_method_scope, :body).fetch(0) }
      let(:f_method_scope) { children(statements.fetch(3), :body).fetch(0) }
      let(:g_call) { children(f_method_scope, :body).fetch(0) }
      let(:local_variable_read_node) { nodes_of_kind(g_call, :local_variable_read).fetch(0) }
      let(:block_node) { nodes_of_kind(statements.fetch(4), :block).fetch(0) }
      let(:x_definition) { variable_definitions.fetch(1) }

      it do
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(g_block_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
        expect(yield_node[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(g_call[:fields].fetch(:type)).to eq(:Float)
        expect(x_definition[:fields].fetch(:type)).to eq(:Float)
      end
    end

    context "with a block that reads a variable set to nil later and goes through & to a method that returns it" do
      let(:source) { <<~RUBY }
        #{prelude}def g(&b) = b
        def f(&) = g(&)
        v = 1
        x = f { v }
        v = nil
      RUBY

      let(:block_node) { nodes_of_kind(statements.fetch(5), :block).fetch(0) }
      let(:local_variable_read_node) { nodes_of_kind(block_node, :local_variable_read).fetch(0) }
      let(:x_definition) { variable_definitions.fetch(2) }

      it do
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(x_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
      end
    end

    context "with blocks of different return types that go through super with & to a method that returns them" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.m(&b) = b
        end
        class B < A
          def self.m(&) = super(&)
        end
        v = 1
        x = B.m { v }
        y = B.m { 2.5 }
        v = nil
      RUBY

      let(:x_definition) { variable_definitions.fetch(2) }
      let(:y_definition) { variable_definitions.fetch(3) }

      it do
        expect(x_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(y_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
      end
    end

    context "with super that passes a block to a method that passes it on with &" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.g(&b) = b
          def self.m(&) = g(&)
        end
        class B < A
          def self.m
            v = 1
            x = super { v }
            v = nil
            x
          end
        end
        y = B.m
      RUBY

      let(:y_definition) { variable_definitions.fetch(1) }

      it { expect(y_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]") }
    end

    context "with blocks that a super without a block hands to a method that returns them" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.m(&b) = b
        end
        class B < A
          def self.m = super
        end
        v = 1
        x = B.m { v }
        y = B.m { 2.5 }
        v = nil
      RUBY

      let(:block_node) { nodes_of_kind(statements.fetch(5), :block).fetch(0) }
      let(:local_variable_read_node) { nodes_of_kind(block_node, :local_variable_read).fetch(0) }
      let(:x_definition) { variable_definitions.fetch(2) }
      let(:y_definition) { variable_definitions.fetch(3) }

      it do
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(x_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(y_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
      end
    end

    context "with blocks that a super in a default value hands to a method that returns them" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.m(&b) = b
        end
        class B < A
          def self.m(a = super()) = a
        end
        v = 1
        x = B.m { v }
        y = B.m { 2.5 }
        v = nil
      RUBY

      let(:x_definition) { variable_definitions.fetch(2) }
      let(:y_definition) { variable_definitions.fetch(3) }

      it do
        expect(x_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(y_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
      end
    end

    context "with super that passes a block to a method whose super reaches a method that passes it on with &" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.g(&b) = b
          def self.m(&) = g(&)
        end
        class B < A
          def self.m = super
        end
        class C < B
          def self.m
            v = 1
            x = super { v }
            v = nil
            x
          end
        end
        y = C.m
      RUBY

      let(:y_definition) { variable_definitions.fetch(1) }

      it { expect(y_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]") }
    end

    context "with a super of a module that reaches a method that returns the block or one that yields" do
      let(:source) { <<~RUBY }
        #{prelude}module Keep
          def m(&b) = b
        end
        module Call
          def m = yield
        end
        module Inherit
          def m = super
        end
        class P
          include Keep
          include Inherit
          def self.new = Primitive.new_instance
        end
        class Q
          include Call
          include Inherit
          def self.new = Primitive.new_instance
        end
        v = 1
        x = P.new.m { v }
        y = Q.new.m { v }
        v = nil
      RUBY

      let(:x_definition) { variable_definitions.fetch(2) }
      let(:y_definition) { variable_definitions.fetch(3) }

      it do
        expect(x_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(y_definition[:fields].fetch(:type)).to eq(:Int32)
      end
    end

    context "with blocks that a super without a block hands to proc" do
      let(:source) { <<~RUBY }
        #{prelude}module Kernel
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Object
          include Kernel
        end
        class Proc
        end
        class A
          def proc = super
          def self.new = Primitive.new_instance
        end
        v = 1
        x = A.new.proc { v }
        y = A.new.proc { 2.5 }
        v = nil
      RUBY

      let(:x_definition) { variable_definitions.fetch(2) }
      let(:y_definition) { variable_definitions.fetch(3) }

      it do
        expect(x_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Int32?]")
        expect(y_definition[:fields].fetch(:type)).to eq(:"Proc[() -> Float]")
      end
    end

    context "with a yield in a method whose body defines a method with a super" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.m(&b) = b
        end
        class B < A
          def self.m
            def n = super
            yield
          end
        end
        v = 1
        x = B.m { v }
        v = nil
      RUBY

      let(:x_definition) { variable_definitions.fetch(2) }

      it { expect(x_definition[:fields].fetch(:type)).to eq(:Int32) }
    end

    context "with || whose left side is an integer and whose right side is a float" do
      let(:source) { <<~RUBY }
        v = 1
        w = v || 2.5
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with && whose left side is false and whose right side is a float" do
      let(:source) { <<~RUBY }
        f = false && 2.5
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with || whose left side is true and whose right side is a float" do
      let(:source) { <<~RUBY }
        g = true || 2.5
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with && whose left side is true and whose right side is a float" do
      let(:source) { <<~RUBY }
        h = true && 2.5
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with && whose left side is a boolean and whose right side assigns an integer" do
      let(:source) { <<~RUBY }
        t = true
        t && (x = 1)
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with an if whose result is discarded and whose branches give an integer and a float" do
      let(:source) { <<~RUBY }
        t = true
        if t then 1 else 2.5 end
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with an if false whose body assigns a float to a local variable that holds an integer" do
      let(:source) { <<~RUBY }
        x = 1
        if false then x = 1.5 end
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with an if whose condition is nil and whose branches give a float and an integer" do
      let(:source) { <<~RUBY }
        z = nil
        w = if z then 2.5 else 3 end
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with an or-assignment of a float to a local variable that holds an integer" do
      let(:source) { <<~RUBY }
        x = 1
        x ||= 2.5
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with a method that returns an integer and then a float" do
      let(:source) { <<~RUBY }
        #{prelude}
        def k
          return 1
          return 2.5
        end
        k
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with a child class that assigns a float to a class variable of its parent that holds an integer" do
      let(:source) { <<~RUBY }
        #{prelude}class Foo
          @@a = 1
        end
        class Bar < Foo
          def self.set(v) = (@@a = v)
        end
        Bar.set(2.5)
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with a local variable assigned a signed integer, an unsigned integer and a float" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :byte, function: :byte, returns: Byte, parameters: {}
        end
        b = 1
        b = 1.byte
        b = 1.5
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with an or-assignment of a float to an attribute whose reader returns an integer" do
      let(:source) { <<~RUBY }
        class Integer
          def x = 1
          def x=(v)
            v
          end
        end
        2.x ||= 2.5
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with an if on false && an assignment whose branches give a float and the assigned value" do
      let(:source) { <<~RUBY }
        if false && (z = true) then y = 2.5 else y = z end
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with an if on true || an assignment whose branches give the assigned value and a float" do
      let(:source) { <<~RUBY }
        if true || (z = true) then y = z else y = 2.5 end
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with a read of a constant whose candidates hold an integer and a float" do
      let(:source) { <<~RUBY }
        #{prelude}
        X = 1
        class Foo
          X = 1.5
          def self.m = X
        end
        Foo.m
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with an assignment of an integer to the constant of a class" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Foo
        end
        Foo = 1
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end
    context "with a break of a float from a block of a method that returns an integer" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Integer
          Primitive.native_def :<, function: :lt_int, returns: Bool, parameters: { other: Int }
          Primitive.native_def :==, function: :eq_int, returns: Bool, parameters: { other: Int }
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
          def times
            i = 0
            while i < self
              yield i
              i += 1
            end
            self
          end
        end
        v = 5.times { |i| break 1.5 if i == 2 }
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with a Proc that its calls pass an integer and a float" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Object
          def keep(&block) = block
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        pr = keep { |x| x }
        pr.call(1)
        pr.call(1.5)
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with a variable of Procs that take different numbers of parameters" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Object
          def keep(&block) = block
        end
        m = keep { |a| a }
        m = keep { |a, b| a }
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with a variable of Procs that take keyword parameters of different names" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        pr = proc { |k: 1| k }
        pr.call
        pr = proc { |j: 1| j }
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with an array literal of an integer and a float" do
      let(:source) { <<~RUBY }
        a = [1, 1.5]
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with an array that holds itself" do
      let(:source) { <<~RUBY }
        #{prelude}class Array
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        g = []
        g[0] = g
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with arrays that one copy of a method makes and that an integer and a float are written to" do
      let(:source) { <<~RUBY }
        #{prelude}class Array
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        def mk = []
        a = mk
        b = mk
        a[0] = 1
        b[0] = 1.5
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with a method that calls itself with a block that wraps what the yield gives in an array" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          def ==(other) = true
          def -(other) = self
        end
        def walk(n) = n == 0 ? [] : walk(n - 1) { [yield] }
        walk(3) { 1 }
      RUBY

      it do
        expect { subject }.to raise_error(BareRuby::Compiler::Error)
      end
    end

    context "with native methods that name a class in a module by its name and by its paths" do
      let(:source) { <<~RUBY }
        #{prelude}class Class
          def new(...) = Primitive.new_instance(...)
        end
        module Board
          class Led
            Primitive.native_def :on, function: :on, returns: nil, parameters: { self: Led }
            Primitive.native_def :off, function: :off, returns: nil, parameters: { self: Board::Led }
            Primitive.native_def :flip, function: :flip, returns: Led, parameters: { self: ::Board::Led, count: Int }
            def initialize = nil
          end
        end
        led = Board::Led.new
        led.on
        led.off
        led.flip(1)
      RUBY

      let(:rows) { nodes_of_kind(tree, :method_definition).select { it[:fields][:kind] == :native_def } }
      let(:variables) { rows.map { |row| children(children(row, :body).fetch(0), :variables) } }
      let(:row_types) { variables.map { |chain| chain.map { it[:fields][:type] } } }
      let(:callees) { statements.last(3).map { it[:fields][:callee] } }

      let(:expected_types) { [%i[Board::Led nil], %i[Board::Led nil], %i[Board::Led Int32 Board::Led]] }

      it { expect(row_types).to eq(expected_types) }
      it { expect(callees).to eq(rows.map { it[:id] }) }
    end

    context "with a native method that names a class of its superclass defined after it" do
      let(:source) { <<~RUBY }
        #{prelude}class Bus
        end
        class Wire < Bus
          Primitive.native_def :send, function: :send, returns: nil, parameters: { packet: Packet }
        end
        class Packet
        end
        class Bus
          class Packet
          end
        end
      RUBY

      let(:row) { nodes_of_kind(tree, :method_definition).fetch(0) }
      let(:packet) { children(children(row, :body).fetch(0), :variables).fetch(1) }

      it { expect(packet[:fields].fetch(:type)).to eq(:"Bus::Packet") }
    end

    context "with a native method that a method of the same name replaces" do
      let(:source) { <<~RUBY }
        #{prelude}class Pin
          Primitive.native_def :level, function: :level, returns: Int?, parameters: { self: Pin, mask: Byte, count: Int }
          def level(mask, count) = count
        end
      RUBY

      let(:row) { nodes_of_kind(tree, :method_definition).fetch(0) }
      let(:row_variables) { children(children(row, :body).fetch(0), :variables) }

      it { expect(row_variables.map { it[:fields][:type] }).to eq(%i[Pin UInt8 Int32 Int32?]) }
    end

    context "with reads of the ends of ranges with both ends, without an end and without a beginning" do
      let(:source) { <<~RUBY }
        #{prelude}class Range
          attr_reader :begin, :end
          def exclude_end? = @exclude_end
          def other = @other
        end
        a = 1..2.5
        a.begin
        a.end
        a.exclude_end?
        a.other
        b = (1...)
        b.end
        c = ..3
        c.begin
      RUBY
      let(:reads) { nodes_of_kind(tree, :instance_variable_read).map { it.fetch(:fields).slice(:name, :type) } }
      let(:calls) { nodes_of_kind(tree, :call).map { it.fetch(:fields).slice(:name, :type) } }

      it do
        expect(reads).to contain_exactly(
          { name: :@begin, type: :Int32 }, { name: :@end, type: :Float }, { name: :@exclude_end, type: :Bool },
          { name: :@other, type: :nil }, { name: :@end, type: :nil }, { name: :@begin, type: :nil }
        )
      end

      it do
        expect(calls).to contain_exactly(
          { name: :begin, type: :Int32 }, { name: :end, type: :Float }, { name: :exclude_end?, type: :Bool },
          { name: :other, type: :nil }, { name: :end, type: :nil }, { name: :begin, type: :nil }
        )
      end
    end
  end
end
