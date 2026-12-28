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

    context "with a rescue modifier whose rescue clause no exception reaches" do
      let(:source) { "a = (1 rescue 2)\n" }
      let(:a_definition) { variable_definitions.fetch(1) }

      let(:write_node) { statements.fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:begin_node) { children(write_node, :value).fetch(0) }
      let(:integer_node) { children(begin_node, :statements).fetch(0) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:integer_node2) { children(rescue_node, :statements).fetch(0) }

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

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(1)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(begin_node[:blocks][:rescue_clauses][:reachable]).to be_nil
        expect(children(begin_node, :rescue_clauses).size).to eq(1)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(1)
        expect(rescue_node[:fields].compact).to be_empty
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(false)
        expect(rescue_node[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node, :statements).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(1)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with a rescue clause that reads its exception only inside it" do
      let(:source) { <<~RUBY }
        begin
          1
        rescue => e
          e
        end
      RUBY

      let(:begin_node) { statements.fetch(0) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:e_definition) { children(rescue_node, :variables).fetch(0) }
      let(:integer_node) { children(begin_node, :statements).fetch(0) }
      let(:local_variable_read_node) { children(rescue_node, :statements).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(1)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(begin_node[:blocks][:rescue_clauses][:reachable]).to be_nil
        expect(children(begin_node, :rescue_clauses).size).to eq(1)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(3)
        expect(rescue_node[:fields].compact.size).to eq(1)
        expect(rescue_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(false)
        expect(rescue_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node, :variables).size).to eq(1)

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(e_definition)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node, :statements).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(4)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node)).to be_empty
      end
    end

    context "with two rescue clauses that read the same exception variable only inside them" do
      let(:source) { <<~RUBY }
        begin
          1
        rescue A => e
          e
        rescue B => e
          e
        end
      RUBY

      let(:begin_node) { statements.fetch(0) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:e_definition) { children(rescue_node, :variables).fetch(0) }
      let(:rescue_node2) { children(begin_node, :rescue_clauses).fetch(1) }
      let(:e_definition2) { children(rescue_node2, :variables).fetch(0) }
      let(:integer_node) { children(begin_node, :statements).fetch(0) }
      let(:constant_read_node) { children(rescue_node, :exceptions).fetch(0) }
      let(:local_variable_read_node) { children(rescue_node, :statements).fetch(0) }
      let(:constant_read_node2) { children(rescue_node2, :exceptions).fetch(0) }
      let(:local_variable_read_node2) { children(rescue_node2, :statements).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(1)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(children(begin_node, :rescue_clauses).size).to eq(2)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(3)
        expect(rescue_node[:fields].compact.size).to eq(1)
        expect(rescue_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(false)
        expect(children(rescue_node, :exceptions).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(3)
        expect(constant_read_node[:fields].compact.size).to eq(3)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node[:fields].fetch(:owners)).to be_empty
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(rescue_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node, :variables).size).to eq(1)

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(e_definition)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node, :statements).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(4)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(5)
        expect(rescue_node2[:fields].compact.size).to eq(1)
        expect(rescue_node2[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node2[:blocks][:exceptions][:reachable]).to be(false)
        expect(children(rescue_node2, :exceptions).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(5)
        expect(constant_read_node2[:fields].compact.size).to eq(3)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node2[:fields].fetch(:owners)).to be_empty
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(rescue_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node2, :variables).size).to eq(1)

        expect(e_definition2[:kind]).to eq(:variable_definition)
        expect(e_definition2[:line]).to be_nil
        expect(e_definition2[:fields].compact.size).to eq(2)
        expect(e_definition2[:fields].fetch(:name)).to eq(:e)
        expect(e_definition2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(e_definition2)).to be_empty
        expect(rescue_node2[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node2, :statements).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(6)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
      end
    end

    context "with a rescue clause inside a rescue clause that reads the outer exception" do
      let(:source) { <<~RUBY }
        begin
          1
        rescue => e
          begin
            2
          rescue
            e
          end
        end
      RUBY

      let(:begin_node) { statements.fetch(0) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:e_definition) { children(rescue_node, :variables).fetch(0) }
      let(:integer_node) { children(begin_node, :statements).fetch(0) }
      let(:begin_node2) { children(rescue_node, :statements).fetch(0) }
      let(:integer_node2) { children(begin_node2, :statements).fetch(0) }
      let(:rescue_node2) { children(begin_node2, :rescue_clauses).fetch(0) }
      let(:local_variable_read_node) { children(rescue_node2, :statements).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(1)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(children(begin_node, :rescue_clauses).size).to eq(1)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(3)
        expect(rescue_node[:fields].compact.size).to eq(1)
        expect(rescue_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(false)
        expect(rescue_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node, :variables).size).to eq(1)

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(e_definition)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node, :statements).size).to eq(1)

        expect(begin_node2[:kind]).to eq(:begin)
        expect(begin_node2[:line]).to eql(4)
        expect(begin_node2[:fields].compact.size).to eq(1)
        expect(begin_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(begin_node2).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node2[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node2, :statements).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(5)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(begin_node2[:blocks][:rescue_clauses][:reachable]).to be_nil
        expect(children(begin_node2, :rescue_clauses).size).to eq(1)

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(6)
        expect(rescue_node2[:fields].compact).to be_empty
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:exceptions, :statements)
        expect(rescue_node2[:blocks][:exceptions][:reachable]).to be(false)
        expect(rescue_node2[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node2, :statements).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(7)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node)).to be_empty
      end
    end

    context "with a rescue clause whose exception variable is read after the begin" do
      let(:source) { <<~RUBY }
        begin
          1
        rescue => e
          e
        end
        e
      RUBY

      let(:e_definition) { variable_definitions.fetch(1) }
      let(:begin_node) { statements.fetch(0) }
      let(:integer_node) { children(begin_node, :statements).fetch(0) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:local_variable_read_node) { children(rescue_node, :statements).fetch(0) }
      let(:local_variable_read_node2) { statements.fetch(1) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(e_definition)).to be_empty
        expect(statements.size).to eq(2)

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(1)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(begin_node[:blocks][:rescue_clauses][:reachable]).to be_nil
        expect(children(begin_node, :rescue_clauses).size).to eq(1)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(3)
        expect(rescue_node[:fields].compact.size).to eq(1)
        expect(rescue_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(false)
        expect(rescue_node[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node, :statements).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(4)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(6)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
      end
    end

    context "with a method defined inside a rescue clause" do
      let(:source) { <<~RUBY }
        #{prelude}begin
          1
        rescue
          def m(a) = a
        end
      RUBY

      let(:begin_node) { statements.fetch(2) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:m_method) { children(rescue_node, :statements).fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(2) }
      let(:a_definition) { children(m_method_scope, :variables).fetch(1) }
      let(:integer_node) { children(begin_node, :statements).fetch(0) }
      let(:parameter_node) { children(m_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(m_method_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.drop(2).size).to eq(1)

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(5)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(children(begin_node, :rescue_clauses).size).to eq(1)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(7)
        expect(rescue_node[:fields].compact).to be_empty
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(false)
        expect(rescue_node[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node, :statements).size).to eq(1)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(8)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(m_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(m_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(8)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(m_method[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(8)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(3)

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

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(8)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
      end
    end

    context "with a local variable that each copy of a rescue clause writes with its own type and then reads" do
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
        class Foo < StandardError
          def code = 1
        end
        class Bar < StandardError
          def code = "b"
        end
        def f = Primitive.raise_exception(Foo)
        def g = Primitive.raise_exception(Bar)
        c = true
        begin
          c ? f : g
        rescue => e
          x = e.code
          x
          nil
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
      let(:foo_class) { statements.fetch(4) }
      let(:foo_class_scope) { children(foo_class, :body).fetch(0) }
      let(:code_method) { children(foo_class_scope, :body).fetch(0) }
      let(:code_method_scope) { children(code_method, :body).fetch(0) }
      let(:return_value3) { children(code_method_scope, :variables).fetch(1) }
      let(:bar_class) { statements.fetch(5) }
      let(:bar_class_scope) { children(bar_class, :body).fetch(0) }
      let(:code_method2) { children(bar_class_scope, :body).fetch(0) }
      let(:code_method2_scope) { children(code_method2, :body).fetch(0) }
      let(:return_value4) { children(code_method2_scope, :variables).fetch(1) }
      let(:f_method) { statements.fetch(6) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:return_value5) { children(f_method_scope, :variables).fetch(1) }
      let(:g_method) { statements.fetch(7) }
      let(:g_method_scope) { children(g_method, :body).fetch(0) }
      let(:return_value6) { children(g_method_scope, :variables).fetch(1) }
      let(:c_definition) { variable_definitions.fetch(1) }
      let(:begin_node) { statements.fetch(9) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:e_definition) { children(rescue_node, :variables).fetch(0) }
      let(:x_definition) { children(rescue_node, :variables).fetch(1) }
      let(:rescue_node2) { children(begin_node, :rescue_clauses).fetch(1) }
      let(:e_definition2) { children(rescue_node2, :variables).fetch(0) }
      let(:x_definition2) { children(rescue_node2, :variables).fetch(1) }
      let(:standard_error_class) { statements.fetch(3) }
      let(:write_c) { statements.fetch(8) }
      let(:write_x) { children(rescue_node, :statements).fetch(0) }
      let(:read_node) { children(rescue_node, :statements).fetch(1) }
      let(:nil_node) { children(rescue_node, :statements).fetch(2) }
      let(:write_x2) { children(rescue_node2, :statements).fetch(0) }
      let(:read_node2) { children(rescue_node2, :statements).fetch(1) }
      let(:nil_node2) { children(rescue_node2, :statements).fetch(2) }
      let(:conditional) { children(begin_node, :statements).fetch(0) }
      let(:constant_read_node) { children(exception_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(exception_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(initialize_method, :positional_parameters).fetch(0) }
      let(:nil_node3) { children(parameter_node, :value).fetch(0) }
      let(:variable_definition_node2) { children(initialize_method_scope, :variables).fetch(0) }
      let(:nil_node4) { children(initialize_method_scope, :body).fetch(0) }
      let(:parameter_node2) { children(initialize_method2, :positional_parameters).fetch(0) }
      let(:nil_node5) { children(parameter_node2, :value).fetch(0) }
      let(:variable_definition_node3) { children(initialize_method2_scope, :variables).fetch(0) }
      let(:nil_node6) { children(initialize_method2_scope, :body).fetch(0) }
      let(:constant_read_node2) { children(standard_error_class, :constant_path).fetch(0) }
      let(:scope_node) { children(standard_error_class, :body).fetch(0) }
      let(:variable_definition_node4) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node3) { children(foo_class, :constant_path).fetch(0) }
      let(:variable_definition_node5) { children(foo_class_scope, :variables).fetch(0) }
      let(:variable_definition_node6) { children(code_method_scope, :variables).fetch(0) }
      let(:integer_node) { children(code_method_scope, :body).fetch(0) }
      let(:constant_read_node4) { children(bar_class, :constant_path).fetch(0) }
      let(:variable_definition_node7) { children(bar_class_scope, :variables).fetch(0) }
      let(:variable_definition_node8) { children(code_method2_scope, :variables).fetch(0) }
      let(:string_node) { children(code_method2_scope, :body).fetch(0) }
      let(:variable_definition_node9) { children(f_method_scope, :variables).fetch(0) }
      let(:raise_exception_node) { children(f_method_scope, :body).fetch(0) }
      let(:argument_node) { children(raise_exception_node, :arguments).fetch(0) }
      let(:constant_read_node5) { children(argument_node, :value).fetch(0) }
      let(:variable_definition_node10) { children(g_method_scope, :variables).fetch(0) }
      let(:raise_exception_node2) { children(g_method_scope, :body).fetch(0) }
      let(:argument_node2) { children(raise_exception_node2, :arguments).fetch(0) }
      let(:constant_read_node6) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_c, :target).fetch(0) }
      let(:true_kind_node) { children(write_c, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_x, :target).fetch(0) }
      let(:call_node) { children(write_x, :value).fetch(0) }
      let(:local_variable_read_node) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_target_node3) { children(write_x2, :target).fetch(0) }
      let(:call_node2) { children(write_x2, :value).fetch(0) }
      let(:local_variable_read_node2) { children(call_node2, :receiver).fetch(0) }
      let(:local_variable_read_node3) { children(conditional, :predicate).fetch(0) }
      let(:call_node3) { children(conditional, :subsequent).fetch(0) }
      let(:call_node4) { children(conditional, :statements).fetch(0) }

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
        expect(statements.drop(2).size).to eq(8)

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
        expect(children(exception_class_scope, :body).size).to eq(2)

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

        expect(nil_node3[:kind]).to eq(:nil)
        expect(nil_node3[:line]).to eql(6)
        expect(nil_node3[:fields].compact).to be_empty
        expect(populated_blocks(nil_node3)).to be_empty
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
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Foo)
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

        expect(nil_node4[:kind]).to eq(:nil)
        expect(nil_node4[:line]).to eql(6)
        expect(nil_node4[:fields].compact).to be_empty
        expect(populated_blocks(nil_node4)).to be_empty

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

        expect(nil_node5[:kind]).to eq(:nil)
        expect(nil_node5[:line]).to eql(6)
        expect(nil_node5[:fields].compact).to be_empty
        expect(populated_blocks(nil_node5)).to be_empty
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
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Bar)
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

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"#<Class:StandardError>")
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(foo_class[:kind]).to eq(:class)
        expect(foo_class[:line]).to eql(10)
        expect(foo_class[:fields].compact.size).to eq(1)
        expect(foo_class[:fields].fetch(:ancestors)).to eq(%i[Foo StandardError Exception Object BasicObject])
        expect(populated_blocks(foo_class).keys).to contain_exactly(:constant_path, :body)
        expect(foo_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(foo_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(10)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(children(foo_class, :body).size).to eq(1)

        expect(foo_class_scope[:kind]).to eq(:scope)
        expect(foo_class_scope[:line]).to eql(10)
        expect(foo_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(foo_class_scope).keys).to contain_exactly(:variables, :body)
        expect(foo_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(foo_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(populated_blocks(variable_definition_node5)).to be_empty
        expect(foo_class_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(foo_class_scope, :body).size).to eq(1)

        expect(code_method[:kind]).to eq(:method_definition)
        expect(code_method[:line]).to eql(11)
        expect(code_method[:fields].compact.size).to eq(4)
        expect(code_method[:fields].fetch(:name)).to eq(:code)
        expect(code_method[:fields].fetch(:kind)).to eq(:def)
        expect(code_method[:fields].fetch(:forwarding)).to be(false)
        expect(code_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(code_method).keys).to contain_exactly(:body)
        expect(code_method[:blocks][:body][:reachable]).to be_nil
        expect(children(code_method, :body).size).to eq(1)

        expect(code_method_scope[:kind]).to eq(:scope)
        expect(code_method_scope[:line]).to eql(11)
        expect(code_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(code_method_scope).keys).to contain_exactly(:variables, :body)
        expect(code_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(code_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:Foo)
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty
        expect(code_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(code_method_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(11)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(bar_class[:kind]).to eq(:class)
        expect(bar_class[:line]).to eql(13)
        expect(bar_class[:fields].compact.size).to eq(1)
        expect(bar_class[:fields].fetch(:ancestors)).to eq(%i[Bar StandardError Exception Object BasicObject])
        expect(populated_blocks(bar_class).keys).to contain_exactly(:constant_path, :body)
        expect(bar_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(bar_class, :constant_path).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(13)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:Bar)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(children(bar_class, :body).size).to eq(1)

        expect(bar_class_scope[:kind]).to eq(:scope)
        expect(bar_class_scope[:line]).to eql(13)
        expect(bar_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(bar_class_scope).keys).to contain_exactly(:variables, :body)
        expect(bar_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(bar_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
        expect(populated_blocks(variable_definition_node7)).to be_empty
        expect(bar_class_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(bar_class_scope, :body).size).to eq(1)

        expect(code_method2[:kind]).to eq(:method_definition)
        expect(code_method2[:line]).to eql(14)
        expect(code_method2[:fields].compact.size).to eq(4)
        expect(code_method2[:fields].fetch(:name)).to eq(:code)
        expect(code_method2[:fields].fetch(:kind)).to eq(:def)
        expect(code_method2[:fields].fetch(:forwarding)).to be(false)
        expect(code_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(code_method2).keys).to contain_exactly(:body)
        expect(code_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(code_method2, :body).size).to eq(1)

        expect(code_method2_scope[:kind]).to eq(:scope)
        expect(code_method2_scope[:line]).to eql(14)
        expect(code_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(code_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(code_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(code_method2_scope, :variables).size).to eq(2)

        expect(variable_definition_node8[:kind]).to eq(:variable_definition)
        expect(variable_definition_node8[:line]).to be_nil
        expect(variable_definition_node8[:fields].compact.size).to eq(2)
        expect(variable_definition_node8[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node8[:fields].fetch(:type)).to eq(:Bar)
        expect(populated_blocks(variable_definition_node8)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:String)
        expect(populated_blocks(return_value4)).to be_empty
        expect(code_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(code_method2_scope, :body).size).to eq(1)

        expect(string_node[:kind]).to eq(:string)
        expect(string_node[:line]).to eql(14)
        expect(string_node[:fields].compact.size).to eq(1)
        expect(string_node[:fields].fetch(:value)).to eq("b")
        expect(populated_blocks(string_node)).to be_empty

        expect(f_method[:kind]).to eq(:method_definition)
        expect(f_method[:line]).to eql(16)
        expect(f_method[:fields].compact.size).to eq(4)
        expect(f_method[:fields].fetch(:name)).to eq(:f)
        expect(f_method[:fields].fetch(:kind)).to eq(:def)
        expect(f_method[:fields].fetch(:forwarding)).to be(false)
        expect(f_method[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(f_method).keys).to contain_exactly(:body)
        expect(children(f_method, :body).size).to eq(1)

        expect(f_method_scope[:kind]).to eq(:scope)
        expect(f_method_scope[:line]).to eql(16)
        expect(f_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method_scope).keys).to contain_exactly(:variables, :body)
        expect(f_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node9[:kind]).to eq(:variable_definition)
        expect(variable_definition_node9[:line]).to be_nil
        expect(variable_definition_node9[:fields].compact.size).to eq(2)
        expect(variable_definition_node9[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node9[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node9)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value5)).to be_empty
        expect(f_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(f_method_scope, :body).size).to eq(1)

        expect(raise_exception_node[:kind]).to eq(:raise_exception)
        expect(raise_exception_node[:line]).to eql(16)
        expect(raise_exception_node[:fields].compact.size).to eq(3)
        expect(raise_exception_node[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node[:fields].fetch(:exception_class)).to eq(:Foo)
        expect(raise_exception_node[:fields].fetch(:callee)).to eql(initialize_method.fetch(:id))
        expect(populated_blocks(raise_exception_node).keys).to contain_exactly(:arguments)
        expect(raise_exception_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(16)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(16)
        expect(constant_read_node5[:fields].compact.size).to eq(4)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node5[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(constant_read_node5[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node5)).to be_empty

        expect(g_method[:kind]).to eq(:method_definition)
        expect(g_method[:line]).to eql(17)
        expect(g_method[:fields].compact.size).to eq(4)
        expect(g_method[:fields].fetch(:name)).to eq(:g)
        expect(g_method[:fields].fetch(:kind)).to eq(:def)
        expect(g_method[:fields].fetch(:forwarding)).to be(false)
        expect(g_method[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(g_method).keys).to contain_exactly(:body)
        expect(children(g_method, :body).size).to eq(1)

        expect(g_method_scope[:kind]).to eq(:scope)
        expect(g_method_scope[:line]).to eql(17)
        expect(g_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(g_method_scope).keys).to contain_exactly(:variables, :body)
        expect(g_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(g_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node10[:kind]).to eq(:variable_definition)
        expect(variable_definition_node10[:line]).to be_nil
        expect(variable_definition_node10[:fields].compact.size).to eq(2)
        expect(variable_definition_node10[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node10[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node10)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value6)).to be_empty
        expect(g_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(g_method_scope, :body).size).to eq(1)

        expect(raise_exception_node2[:kind]).to eq(:raise_exception)
        expect(raise_exception_node2[:line]).to eql(17)
        expect(raise_exception_node2[:fields].compact.size).to eq(3)
        expect(raise_exception_node2[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node2[:fields].fetch(:exception_class)).to eq(:Bar)
        expect(raise_exception_node2[:fields].fetch(:callee)).to eql(initialize_method2.fetch(:id))
        expect(populated_blocks(raise_exception_node2).keys).to contain_exactly(:arguments)
        expect(raise_exception_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(17)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(17)
        expect(constant_read_node6[:fields].compact.size).to eq(4)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:Bar)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node6[:fields].fetch(:type)).to eq(:"#<Class:Bar>")
        expect(constant_read_node6[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node6)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(18)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(18)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(18)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(19)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:rescue_clauses, :statements)
        expect(children(begin_node, :rescue_clauses).size).to eq(2)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(21)
        expect(rescue_node[:fields].compact.size).to eq(2)
        expect(rescue_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(rescue_node[:fields].fetch(:exception_class)).to eq(:Foo)
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node, :variables).size).to eq(2)

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:Foo)
        expect(populated_blocks(e_definition)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node, :statements).size).to eq(3)

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(22)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(22)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_x[:blocks][:value][:reachable]).to be_nil
        expect(children(write_x, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(22)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:code)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(code_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(22)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Foo)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(read_node[:kind]).to eq(:local_variable_read)
        expect(read_node[:line]).to eql(23)
        expect(read_node[:fields].compact.size).to eq(2)
        expect(read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(read_node)).to be_empty

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(24)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(21)
        expect(rescue_node2[:fields].compact.size).to eq(2)
        expect(rescue_node2[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(rescue_node2[:fields].fetch(:exception_class)).to eq(:Bar)
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node2[:blocks][:exceptions][:reachable]).to be(true)
        expect(rescue_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node2, :variables).size).to eq(2)

        expect(e_definition2[:kind]).to eq(:variable_definition)
        expect(e_definition2[:line]).to be_nil
        expect(e_definition2[:fields].compact.size).to eq(2)
        expect(e_definition2[:fields].fetch(:name)).to eq(:e)
        expect(e_definition2[:fields].fetch(:type)).to eq(:Bar)
        expect(populated_blocks(e_definition2)).to be_empty

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(2)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(x_definition2[:fields].fetch(:type)).to eq(:String)
        expect(populated_blocks(x_definition2)).to be_empty
        expect(rescue_node2[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node2, :statements).size).to eq(3)

        expect(write_x2[:kind]).to eq(:write)
        expect(write_x2[:line]).to eql(22)
        expect(write_x2[:fields].compact).to be_empty
        expect(populated_blocks(write_x2).keys).to contain_exactly(:target, :value)
        expect(write_x2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x2, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(22)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_x2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_x2, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(22)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:code)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(code_method2.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:String)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(22)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Bar)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(read_node2[:kind]).to eq(:local_variable_read)
        expect(read_node2[:line]).to eql(23)
        expect(read_node2[:fields].compact.size).to eq(2)
        expect(read_node2[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(read_node2[:fields].fetch(:type)).to eq(:String)
        expect(populated_blocks(read_node2)).to be_empty

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(24)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty
        expect(children(begin_node, :statements).size).to eq(1)

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(20)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(conditional).keys).to contain_exactly(:predicate, :subsequent, :statements)
        expect(conditional[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional, :predicate).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(20)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional, :subsequent).size).to eq(1)

        expect(call_node3[:kind]).to eq(:call)
        expect(call_node3[:line]).to eql(20)
        expect(call_node3[:fields].compact.size).to eq(6)
        expect(call_node3[:fields].fetch(:name)).to eq(:g)
        expect(call_node3[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node3[:fields].fetch(:forwarding)).to be(false)
        expect(call_node3[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node3[:fields].fetch(:callee)).to eql(g_method.fetch(:id))
        expect(call_node3[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node3)).to be_empty
        expect(conditional[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional, :statements).size).to eq(1)

        expect(call_node4[:kind]).to eq(:call)
        expect(call_node4[:line]).to eql(20)
        expect(call_node4[:fields].compact.size).to eq(6)
        expect(call_node4[:fields].fetch(:name)).to eq(:f)
        expect(call_node4[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node4[:fields].fetch(:forwarding)).to be(false)
        expect(call_node4[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node4[:fields].fetch(:callee)).to eql(f_method.fetch(:id))
        expect(call_node4[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node4)).to be_empty
      end
    end

    context "with locals a rescue clause reads before writing them, reads after the begin or takes as parameters" do
      let(:source) { <<~RUBY }
        #{prelude}def m(a)
          1
        rescue
          a = 2
          a
        end
        begin
          1
        rescue
          x = x
          y = 2
        end
        y
      RUBY

      let(:m_method) { statements.fetch(2) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(2) }
      let(:a_definition) { children(m_method_scope, :variables).fetch(1) }
      let(:x_definition) { variable_definitions.fetch(1) }
      let(:y_definition) { variable_definitions.fetch(2) }
      let(:begin_node) { statements.fetch(3) }
      let(:read_node) { statements.fetch(4) }
      let(:parameter_node) { children(m_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:begin_node2) { children(m_method_scope, :body).fetch(0) }
      let(:integer_node) { children(begin_node2, :statements).fetch(0) }
      let(:rescue_node) { children(begin_node2, :rescue_clauses).fetch(0) }
      let(:write_node) { children(rescue_node, :statements).fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:integer_node2) { children(write_node, :value).fetch(0) }
      let(:local_variable_read_node) { children(rescue_node, :statements).fetch(1) }
      let(:integer_node3) { children(begin_node, :statements).fetch(0) }
      let(:rescue_node2) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:write_node2) { children(rescue_node2, :statements).fetch(0) }
      let(:local_variable_target_node2) { children(write_node2, :target).fetch(0) }
      let(:local_variable_read_node2) { children(write_node2, :value).fetch(0) }
      let(:write_node3) { children(rescue_node2, :statements).fetch(1) }
      let(:local_variable_target_node3) { children(write_node3, :target).fetch(0) }
      let(:integer_node4) { children(write_node3, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(3)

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
        expect(x_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(x_definition)).to be_empty

        expect(y_definition[:kind]).to eq(:variable_definition)
        expect(y_definition[:line]).to be_nil
        expect(y_definition[:fields].compact.size).to eq(2)
        expect(y_definition[:fields].fetch(:name)).to eq(:y)
        expect(y_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(y_definition)).to be_empty
        expect(statements.drop(2).size).to eq(3)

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
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(5)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(3)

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

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(begin_node2[:kind]).to eq(:begin)
        expect(begin_node2[:line]).to eql(5)
        expect(begin_node2[:fields].compact).to be_empty
        expect(populated_blocks(begin_node2).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node2[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node2, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(begin_node2[:blocks][:rescue_clauses][:reachable]).to be_nil
        expect(children(begin_node2, :rescue_clauses).size).to eq(1)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(7)
        expect(rescue_node[:fields].compact).to be_empty
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:statements)
        expect(rescue_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(rescue_node, :statements).size).to eq(2)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(8)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(8)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(8)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(9)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(11)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(12)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
        expect(children(begin_node, :rescue_clauses).size).to eq(1)

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(13)
        expect(rescue_node2[:fields].compact).to be_empty
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:exceptions, :statements)
        expect(rescue_node2[:blocks][:exceptions][:reachable]).to be(false)
        expect(rescue_node2[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node2, :statements).size).to eq(2)

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(14)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(14)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(14)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(write_node3[:kind]).to eq(:write)
        expect(write_node3[:line]).to eql(15)
        expect(write_node3[:fields].compact).to be_empty
        expect(populated_blocks(write_node3).keys).to contain_exactly(:target, :value)
        expect(write_node3[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node3, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(15)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node3, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(15)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(read_node[:kind]).to eq(:local_variable_read)
        expect(read_node[:line]).to eql(17)
        expect(read_node[:fields].compact.size).to eq(2)
        expect(read_node[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(read_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(read_node)).to be_empty
      end
    end

    context "with locals a rescue clause writes on every way that reaches a read of them" do
      let(:source) { <<~RUBY }
        c = true
        begin
          1
        rescue
          if c
            a = 1
          else
            a = 2
          end
          a
          unless c
            b = 1
          else
            b = 2
          end
          b
          case
          when c then d = 1
          else d = 2
          end
          d
          while c
            if c
              g = 1
            else
              break
            end
            g
          end
          if c
            f = 1
          else
            retry
          end
          f
          begin
            1
          ensure
            h = 1
          end
          h
          if c
            q = 1
          else
            Primitive.raise_exception
          end
          q
        end
      RUBY

      let(:c_definition) { variable_definitions.fetch(1) }
      let(:begin_node) { statements.fetch(1) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:a_definition) { children(rescue_node, :variables).fetch(0) }
      let(:b_definition) { children(rescue_node, :variables).fetch(1) }
      let(:d_definition) { children(rescue_node, :variables).fetch(2) }
      let(:g_definition) { children(rescue_node, :variables).fetch(3) }
      let(:while_node) { children(rescue_node, :statements).fetch(6) }
      let(:f_definition) { children(rescue_node, :variables).fetch(4) }
      let(:begin_node2) { children(rescue_node, :statements).fetch(9) }
      let(:h_definition) { children(rescue_node, :variables).fetch(5) }
      let(:q_definition) { children(rescue_node, :variables).fetch(6) }
      let(:write_c) { statements.fetch(0) }
      let(:conditional) { children(rescue_node, :statements).fetch(0) }
      let(:read_node) { children(rescue_node, :statements).fetch(1) }
      let(:conditional2) { children(rescue_node, :statements).fetch(2) }
      let(:read_node2) { children(rescue_node, :statements).fetch(3) }
      let(:case_node) { children(rescue_node, :statements).fetch(4) }
      let(:read_node3) { children(rescue_node, :statements).fetch(5) }
      let(:conditional3) { children(rescue_node, :statements).fetch(7) }
      let(:read_node4) { children(rescue_node, :statements).fetch(8) }
      let(:read_node5) { children(rescue_node, :statements).fetch(10) }
      let(:conditional4) { children(rescue_node, :statements).fetch(11) }
      let(:read_node6) { children(rescue_node, :statements).fetch(12) }
      let(:local_variable_target_node) { children(write_c, :target).fetch(0) }
      let(:true_kind_node) { children(write_c, :value).fetch(0) }
      let(:integer_node) { children(begin_node, :statements).fetch(0) }
      let(:local_variable_read_node) { children(conditional, :predicate).fetch(0) }
      let(:write_node) { children(conditional, :statements).fetch(0) }
      let(:local_variable_target_node2) { children(write_node, :target).fetch(0) }
      let(:integer_node2) { children(write_node, :value).fetch(0) }
      let(:write_node2) { children(conditional, :subsequent).fetch(0) }
      let(:local_variable_target_node3) { children(write_node2, :target).fetch(0) }
      let(:integer_node3) { children(write_node2, :value).fetch(0) }
      let(:local_variable_read_node2) { children(conditional2, :predicate).fetch(0) }
      let(:write_node3) { children(conditional2, :statements).fetch(0) }
      let(:local_variable_target_node4) { children(write_node3, :target).fetch(0) }
      let(:integer_node4) { children(write_node3, :value).fetch(0) }
      let(:write_node4) { children(conditional2, :subsequent).fetch(0) }
      let(:local_variable_target_node5) { children(write_node4, :target).fetch(0) }
      let(:integer_node5) { children(write_node4, :value).fetch(0) }
      let(:write_node5) { children(case_node, :else_clause).fetch(0) }
      let(:local_variable_target_node6) { children(write_node5, :target).fetch(0) }
      let(:integer_node6) { children(write_node5, :value).fetch(0) }
      let(:when_node) { children(case_node, :conditions).fetch(0) }
      let(:local_variable_read_node3) { children(when_node, :conditions).fetch(0) }
      let(:write_node6) { children(when_node, :statements).fetch(0) }
      let(:local_variable_target_node7) { children(write_node6, :target).fetch(0) }
      let(:integer_node7) { children(write_node6, :value).fetch(0) }
      let(:local_variable_read_node4) { children(while_node, :predicate).fetch(0) }
      let(:if_node) { children(while_node, :statements).fetch(0) }
      let(:local_variable_read_node5) { children(if_node, :predicate).fetch(0) }
      let(:write_node7) { children(if_node, :statements).fetch(0) }
      let(:local_variable_target_node8) { children(write_node7, :target).fetch(0) }
      let(:integer_node8) { children(write_node7, :value).fetch(0) }
      let(:break_node) { children(if_node, :subsequent).fetch(0) }
      let(:local_variable_read_node6) { children(while_node, :statements).fetch(1) }
      let(:local_variable_read_node7) { children(conditional3, :predicate).fetch(0) }
      let(:write_node8) { children(conditional3, :statements).fetch(0) }
      let(:local_variable_target_node9) { children(write_node8, :target).fetch(0) }
      let(:integer_node9) { children(write_node8, :value).fetch(0) }
      let(:retry_node) { children(conditional3, :subsequent).fetch(0) }
      let(:integer_node10) { children(begin_node2, :statements).fetch(0) }
      let(:ensure_node) { children(begin_node2, :ensure_clause).fetch(0) }
      let(:write_node9) { children(ensure_node, :statements).fetch(0) }
      let(:local_variable_target_node10) { children(write_node9, :target).fetch(0) }
      let(:integer_node11) { children(write_node9, :value).fetch(0) }
      let(:local_variable_read_node8) { children(conditional4, :predicate).fetch(0) }
      let(:write_node10) { children(conditional4, :statements).fetch(0) }
      let(:local_variable_target_node11) { children(write_node10, :target).fetch(0) }
      let(:integer_node12) { children(write_node10, :value).fetch(0) }
      let(:raise_exception_node) { children(conditional4, :subsequent).fetch(0) }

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
        expect(statements.size).to eq(2)

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(1)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(1)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(2)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(3)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(children(begin_node, :rescue_clauses).size).to eq(1)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(4)
        expect(rescue_node[:fields].compact).to be_empty
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(false)
        expect(rescue_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node, :variables).size).to eq(7)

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

        expect(d_definition[:kind]).to eq(:variable_definition)
        expect(d_definition[:line]).to be_nil
        expect(d_definition[:fields].compact.size).to eq(2)
        expect(d_definition[:fields].fetch(:name)).to eq(:d)
        expect(d_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(d_definition)).to be_empty

        expect(g_definition[:kind]).to eq(:variable_definition)
        expect(g_definition[:line]).to be_nil
        expect(g_definition[:fields].compact.size).to eq(2)
        expect(g_definition[:fields].fetch(:name)).to eq(:g)
        expect(g_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(g_definition)).to be_empty

        expect(f_definition[:kind]).to eq(:variable_definition)
        expect(f_definition[:line]).to be_nil
        expect(f_definition[:fields].compact.size).to eq(2)
        expect(f_definition[:fields].fetch(:name)).to eq(:f)
        expect(f_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(f_definition)).to be_empty

        expect(h_definition[:kind]).to eq(:variable_definition)
        expect(h_definition[:line]).to be_nil
        expect(h_definition[:fields].compact.size).to eq(2)
        expect(h_definition[:fields].fetch(:name)).to eq(:h)
        expect(h_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(h_definition)).to be_empty

        expect(q_definition[:kind]).to eq(:variable_definition)
        expect(q_definition[:line]).to be_nil
        expect(q_definition[:fields].compact.size).to eq(2)
        expect(q_definition[:fields].fetch(:name)).to eq(:q)
        expect(q_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(q_definition)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node, :statements).size).to eq(13)

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(5)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(conditional).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(conditional[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(5)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(conditional[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional, :statements).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(6)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(6)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(6)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional, :subsequent).size).to eq(1)

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(8)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(8)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(8)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(read_node[:kind]).to eq(:local_variable_read)
        expect(read_node[:line]).to eql(10)
        expect(read_node[:fields].compact.size).to eq(2)
        expect(read_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(read_node)).to be_empty

        expect(conditional2[:kind]).to eq(:if)
        expect(conditional2[:line]).to eql(11)
        expect(conditional2[:fields].compact.size).to eq(1)
        expect(conditional2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(conditional2).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(conditional2[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional2, :predicate).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(11)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(conditional2[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional2, :statements).size).to eq(1)

        expect(write_node3[:kind]).to eq(:write)
        expect(write_node3[:line]).to eql(14)
        expect(write_node3[:fields].compact).to be_empty
        expect(populated_blocks(write_node3).keys).to contain_exactly(:target, :value)
        expect(write_node3[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node3, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(14)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node3, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(14)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node4)).to be_empty
        expect(conditional2[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional2, :subsequent).size).to eq(1)

        expect(write_node4[:kind]).to eq(:write)
        expect(write_node4[:line]).to eql(12)
        expect(write_node4[:fields].compact).to be_empty
        expect(populated_blocks(write_node4).keys).to contain_exactly(:target, :value)
        expect(write_node4[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node4, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(12)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node4, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(12)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(read_node2[:kind]).to eq(:local_variable_read)
        expect(read_node2[:line]).to eql(16)
        expect(read_node2[:fields].compact.size).to eq(2)
        expect(read_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(read_node2)).to be_empty

        expect(case_node[:kind]).to eq(:case)
        expect(case_node[:line]).to eql(17)
        expect(case_node[:fields].compact.size).to eq(1)
        expect(case_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(case_node).keys).to contain_exactly(:else_clause, :conditions)
        expect(case_node[:blocks][:else_clause][:reachable]).to be_nil
        expect(children(case_node, :else_clause).size).to eq(1)

        expect(write_node5[:kind]).to eq(:write)
        expect(write_node5[:line]).to eql(19)
        expect(write_node5[:fields].compact).to be_empty
        expect(populated_blocks(write_node5).keys).to contain_exactly(:target, :value)
        expect(write_node5[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node5, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(19)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(write_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node5, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(19)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node6)).to be_empty
        expect(children(case_node, :conditions).size).to eq(1)

        expect(when_node[:kind]).to eq(:when)
        expect(when_node[:line]).to eql(18)
        expect(when_node[:fields].compact).to be_empty
        expect(populated_blocks(when_node).keys).to contain_exactly(:conditions, :statements)
        expect(when_node[:blocks][:conditions][:reachable]).to be_nil
        expect(children(when_node, :conditions).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(18)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(when_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(when_node, :statements).size).to eq(1)

        expect(write_node6[:kind]).to eq(:write)
        expect(write_node6[:line]).to eql(18)
        expect(write_node6[:fields].compact).to be_empty
        expect(populated_blocks(write_node6).keys).to contain_exactly(:target, :value)
        expect(write_node6[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node6, :target).size).to eq(1)

        expect(local_variable_target_node7[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node7[:line]).to eql(18)
        expect(local_variable_target_node7[:fields].compact.size).to eq(1)
        expect(local_variable_target_node7[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node7)).to be_empty
        expect(write_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node6, :value).size).to eq(1)

        expect(integer_node7[:kind]).to eq(:integer)
        expect(integer_node7[:line]).to eql(18)
        expect(integer_node7[:fields].compact.size).to eq(1)
        expect(integer_node7[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node7)).to be_empty

        expect(read_node3[:kind]).to eq(:local_variable_read)
        expect(read_node3[:line]).to eql(21)
        expect(read_node3[:fields].compact.size).to eq(2)
        expect(read_node3[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(read_node3)).to be_empty

        expect(while_node[:kind]).to eq(:while)
        expect(while_node[:line]).to eql(22)
        expect(while_node[:fields].compact.size).to eq(2)
        expect(while_node[:fields].fetch(:begin_modifier)).to be(false)
        expect(while_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(while_node).keys).to contain_exactly(:predicate, :statements)
        expect(while_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(while_node, :predicate).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(22)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(while_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(while_node, :statements).size).to eq(2)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(23)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(23)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(write_node7[:kind]).to eq(:write)
        expect(write_node7[:line]).to eql(24)
        expect(write_node7[:fields].compact).to be_empty
        expect(populated_blocks(write_node7).keys).to contain_exactly(:target, :value)
        expect(write_node7[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node7, :target).size).to eq(1)

        expect(local_variable_target_node8[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node8[:line]).to eql(24)
        expect(local_variable_target_node8[:fields].compact.size).to eq(1)
        expect(local_variable_target_node8[:fields].fetch(:variable)).to eql(g_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node8)).to be_empty
        expect(write_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node7, :value).size).to eq(1)

        expect(integer_node8[:kind]).to eq(:integer)
        expect(integer_node8[:line]).to eql(24)
        expect(integer_node8[:fields].compact.size).to eq(1)
        expect(integer_node8[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node8)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(break_node[:kind]).to eq(:break)
        expect(break_node[:line]).to eql(26)
        expect(break_node[:fields].compact.size).to eq(1)
        expect(break_node[:fields].fetch(:target)).to eql(while_node.fetch(:id))
        expect(populated_blocks(break_node)).to be_empty

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(28)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(g_definition.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node6)).to be_empty

        expect(conditional3[:kind]).to eq(:if)
        expect(conditional3[:line]).to eql(30)
        expect(conditional3[:fields].compact.size).to eq(1)
        expect(conditional3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(conditional3).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(conditional3[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional3, :predicate).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(30)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(conditional3[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional3, :statements).size).to eq(1)

        expect(write_node8[:kind]).to eq(:write)
        expect(write_node8[:line]).to eql(31)
        expect(write_node8[:fields].compact).to be_empty
        expect(populated_blocks(write_node8).keys).to contain_exactly(:target, :value)
        expect(write_node8[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node8, :target).size).to eq(1)

        expect(local_variable_target_node9[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node9[:line]).to eql(31)
        expect(local_variable_target_node9[:fields].compact.size).to eq(1)
        expect(local_variable_target_node9[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node9)).to be_empty
        expect(write_node8[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node8, :value).size).to eq(1)

        expect(integer_node9[:kind]).to eq(:integer)
        expect(integer_node9[:line]).to eql(31)
        expect(integer_node9[:fields].compact.size).to eq(1)
        expect(integer_node9[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node9)).to be_empty
        expect(conditional3[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional3, :subsequent).size).to eq(1)

        expect(retry_node[:kind]).to eq(:retry)
        expect(retry_node[:line]).to eql(33)
        expect(retry_node[:fields].compact.size).to eq(1)
        expect(retry_node[:fields].fetch(:target)).to eql(begin_node.fetch(:id))
        expect(populated_blocks(retry_node)).to be_empty

        expect(read_node4[:kind]).to eq(:local_variable_read)
        expect(read_node4[:line]).to eql(35)
        expect(read_node4[:fields].compact.size).to eq(2)
        expect(read_node4[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(read_node4)).to be_empty

        expect(begin_node2[:kind]).to eq(:begin)
        expect(begin_node2[:line]).to eql(36)
        expect(begin_node2[:fields].compact.size).to eq(1)
        expect(begin_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(begin_node2).keys).to contain_exactly(:statements, :ensure_clause)
        expect(begin_node2[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node2, :statements).size).to eq(1)

        expect(integer_node10[:kind]).to eq(:integer)
        expect(integer_node10[:line]).to eql(37)
        expect(integer_node10[:fields].compact.size).to eq(1)
        expect(integer_node10[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node10)).to be_empty
        expect(begin_node2[:blocks][:ensure_clause][:reachable]).to be_nil
        expect(children(begin_node2, :ensure_clause).size).to eq(1)

        expect(ensure_node[:kind]).to eq(:ensure)
        expect(ensure_node[:line]).to eql(38)
        expect(ensure_node[:fields].compact.size).to eq(2)
        expect(ensure_node[:fields].fetch(:kind)).to eq(:normal)
        expect(ensure_node[:fields].fetch(:source)).to eql(begin_node2.fetch(:id))
        expect(populated_blocks(ensure_node).keys).to contain_exactly(:statements)
        expect(ensure_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(ensure_node, :statements).size).to eq(1)

        expect(write_node9[:kind]).to eq(:write)
        expect(write_node9[:line]).to eql(39)
        expect(write_node9[:fields].compact).to be_empty
        expect(populated_blocks(write_node9).keys).to contain_exactly(:target, :value)
        expect(write_node9[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node9, :target).size).to eq(1)

        expect(local_variable_target_node10[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node10[:line]).to eql(39)
        expect(local_variable_target_node10[:fields].compact.size).to eq(1)
        expect(local_variable_target_node10[:fields].fetch(:variable)).to eql(h_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node10)).to be_empty
        expect(write_node9[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node9, :value).size).to eq(1)

        expect(integer_node11[:kind]).to eq(:integer)
        expect(integer_node11[:line]).to eql(39)
        expect(integer_node11[:fields].compact.size).to eq(1)
        expect(integer_node11[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node11)).to be_empty

        expect(read_node5[:kind]).to eq(:local_variable_read)
        expect(read_node5[:line]).to eql(41)
        expect(read_node5[:fields].compact.size).to eq(2)
        expect(read_node5[:fields].fetch(:variable)).to eql(h_definition.fetch(:id))
        expect(read_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(read_node5)).to be_empty

        expect(conditional4[:kind]).to eq(:if)
        expect(conditional4[:line]).to eql(42)
        expect(conditional4[:fields].compact.size).to eq(1)
        expect(conditional4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(conditional4).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(conditional4[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional4, :predicate).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(42)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node8)).to be_empty
        expect(conditional4[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional4, :statements).size).to eq(1)

        expect(write_node10[:kind]).to eq(:write)
        expect(write_node10[:line]).to eql(43)
        expect(write_node10[:fields].compact).to be_empty
        expect(populated_blocks(write_node10).keys).to contain_exactly(:target, :value)
        expect(write_node10[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node10, :target).size).to eq(1)

        expect(local_variable_target_node11[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node11[:line]).to eql(43)
        expect(local_variable_target_node11[:fields].compact.size).to eq(1)
        expect(local_variable_target_node11[:fields].fetch(:variable)).to eql(q_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node11)).to be_empty
        expect(write_node10[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node10, :value).size).to eq(1)

        expect(integer_node12[:kind]).to eq(:integer)
        expect(integer_node12[:line]).to eql(43)
        expect(integer_node12[:fields].compact.size).to eq(1)
        expect(integer_node12[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node12)).to be_empty
        expect(conditional4[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional4, :subsequent).size).to eq(1)

        expect(raise_exception_node[:kind]).to eq(:raise_exception)
        expect(raise_exception_node[:line]).to eql(45)
        expect(raise_exception_node[:fields].compact.size).to eq(1)
        expect(raise_exception_node[:fields].fetch(:forwarding)).to be(false)
        expect(populated_blocks(raise_exception_node)).to be_empty

        expect(read_node6[:kind]).to eq(:local_variable_read)
        expect(read_node6[:line]).to eql(47)
        expect(read_node6[:fields].compact.size).to eq(2)
        expect(read_node6[:fields].fetch(:variable)).to eql(q_definition.fetch(:id))
        expect(read_node6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(read_node6)).to be_empty
      end
    end

    context "with locals a rescue clause writes on some ways that reach a read of them" do
      let(:source) { <<~RUBY }
        c = true
        begin
          1
        rescue
          if c
            a = 1
          end
          a
          c && b = true
          b
          c || d = true
          d
          while c
            g = 1
          end
          g
          begin
            f = 1
          rescue
          end
          f
          x ||= 1
          c&.foo(m = 1)
          m
          begin
            k = 1
          end while c
          k
        end
      RUBY

      let(:c_definition) { variable_definitions.fetch(1) }
      let(:a_definition) { variable_definitions.fetch(2) }
      let(:b_definition) { variable_definitions.fetch(3) }
      let(:d_definition) { variable_definitions.fetch(4) }
      let(:g_definition) { variable_definitions.fetch(5) }
      let(:f_definition) { variable_definitions.fetch(6) }
      let(:x_definition) { variable_definitions.fetch(7) }
      let(:m_definition) { variable_definitions.fetch(8) }
      let(:k_definition) { variable_definitions.fetch(9) }
      let(:write_c) { statements.fetch(0) }
      let(:begin_node) { statements.fetch(1) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:conditional) { children(rescue_node, :statements).fetch(0) }
      let(:read_node) { children(rescue_node, :statements).fetch(1) }
      let(:and_node) { children(rescue_node, :statements).fetch(2) }
      let(:read_node2) { children(rescue_node, :statements).fetch(3) }
      let(:or_node) { children(rescue_node, :statements).fetch(4) }
      let(:read_node3) { children(rescue_node, :statements).fetch(5) }
      let(:while_node) { children(rescue_node, :statements).fetch(6) }
      let(:read_node4) { children(rescue_node, :statements).fetch(7) }
      let(:begin_node2) { children(rescue_node, :statements).fetch(8) }
      let(:read_node5) { children(rescue_node, :statements).fetch(9) }
      let(:or_node2) { children(rescue_node, :statements).fetch(10) }
      let(:foo_call) { children(rescue_node, :statements).fetch(11) }
      let(:read_node6) { children(rescue_node, :statements).fetch(12) }
      let(:while_node2) { children(rescue_node, :statements).fetch(13) }
      let(:read_node7) { children(rescue_node, :statements).fetch(14) }
      let(:local_variable_target_node) { children(write_c, :target).fetch(0) }
      let(:true_kind_node) { children(write_c, :value).fetch(0) }
      let(:integer_node) { children(begin_node, :statements).fetch(0) }
      let(:local_variable_read_node) { children(conditional, :predicate).fetch(0) }
      let(:write_node) { children(conditional, :statements).fetch(0) }
      let(:local_variable_target_node2) { children(write_node, :target).fetch(0) }
      let(:integer_node2) { children(write_node, :value).fetch(0) }
      let(:local_variable_read_node2) { children(and_node, :left).fetch(0) }
      let(:write_node2) { children(and_node, :right).fetch(0) }
      let(:local_variable_target_node3) { children(write_node2, :target).fetch(0) }
      let(:true_kind_node2) { children(write_node2, :value).fetch(0) }
      let(:local_variable_read_node3) { children(or_node, :left).fetch(0) }
      let(:write_node3) { children(or_node, :right).fetch(0) }
      let(:local_variable_target_node4) { children(write_node3, :target).fetch(0) }
      let(:true_kind_node3) { children(write_node3, :value).fetch(0) }
      let(:local_variable_read_node4) { children(while_node, :predicate).fetch(0) }
      let(:write_node4) { children(while_node, :statements).fetch(0) }
      let(:local_variable_target_node5) { children(write_node4, :target).fetch(0) }
      let(:integer_node3) { children(write_node4, :value).fetch(0) }
      let(:write_node5) { children(begin_node2, :statements).fetch(0) }
      let(:local_variable_target_node6) { children(write_node5, :target).fetch(0) }
      let(:integer_node4) { children(write_node5, :value).fetch(0) }
      let(:rescue_node2) { children(begin_node2, :rescue_clauses).fetch(0) }
      let(:local_variable_read_node5) { children(or_node2, :left).fetch(0) }
      let(:write_node6) { children(or_node2, :right).fetch(0) }
      let(:local_variable_target_node7) { children(write_node6, :target).fetch(0) }
      let(:integer_node5) { children(write_node6, :value).fetch(0) }
      let(:local_variable_read_node6) { children(foo_call, :receiver).fetch(0) }
      let(:argument_node) { children(foo_call, :arguments).fetch(0) }
      let(:write_node7) { children(argument_node, :value).fetch(0) }
      let(:local_variable_target_node8) { children(write_node7, :target).fetch(0) }
      let(:integer_node6) { children(write_node7, :value).fetch(0) }
      let(:local_variable_read_node7) { children(while_node2, :predicate).fetch(0) }
      let(:write_node8) { children(while_node2, :statements).fetch(0) }
      let(:local_variable_target_node9) { children(write_node8, :target).fetch(0) }
      let(:integer_node7) { children(write_node8, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(10)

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
        expect(b_definition[:fields].fetch(:type)).to eq(:Bool?)
        expect(populated_blocks(b_definition)).to be_empty

        expect(d_definition[:kind]).to eq(:variable_definition)
        expect(d_definition[:line]).to be_nil
        expect(d_definition[:fields].compact.size).to eq(2)
        expect(d_definition[:fields].fetch(:name)).to eq(:d)
        expect(d_definition[:fields].fetch(:type)).to eq(:Bool?)
        expect(populated_blocks(d_definition)).to be_empty

        expect(g_definition[:kind]).to eq(:variable_definition)
        expect(g_definition[:line]).to be_nil
        expect(g_definition[:fields].compact.size).to eq(2)
        expect(g_definition[:fields].fetch(:name)).to eq(:g)
        expect(g_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(g_definition)).to be_empty

        expect(f_definition[:kind]).to eq(:variable_definition)
        expect(f_definition[:line]).to be_nil
        expect(f_definition[:fields].compact.size).to eq(2)
        expect(f_definition[:fields].fetch(:name)).to eq(:f)
        expect(f_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(f_definition)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(x_definition)).to be_empty

        expect(m_definition[:kind]).to eq(:variable_definition)
        expect(m_definition[:line]).to be_nil
        expect(m_definition[:fields].compact.size).to eq(2)
        expect(m_definition[:fields].fetch(:name)).to eq(:m)
        expect(m_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(m_definition)).to be_empty

        expect(k_definition[:kind]).to eq(:variable_definition)
        expect(k_definition[:line]).to be_nil
        expect(k_definition[:fields].compact.size).to eq(2)
        expect(k_definition[:fields].fetch(:name)).to eq(:k)
        expect(k_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(k_definition)).to be_empty
        expect(statements.size).to eq(2)

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(1)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(1)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(2)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(3)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(children(begin_node, :rescue_clauses).size).to eq(1)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(4)
        expect(rescue_node[:fields].compact).to be_empty
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(false)
        expect(rescue_node[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node, :statements).size).to eq(15)

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(5)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(conditional).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(conditional[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(5)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(conditional[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional, :statements).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(6)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(6)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(6)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional, :subsequent).size).to eq(0)

        expect(read_node[:kind]).to eq(:local_variable_read)
        expect(read_node[:line]).to eql(8)
        expect(read_node[:fields].compact.size).to eq(2)
        expect(read_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(read_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(read_node)).to be_empty

        expect(and_node[:kind]).to eq(:and)
        expect(and_node[:line]).to eql(9)
        expect(and_node[:fields].compact.size).to eq(1)
        expect(and_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(and_node).keys).to contain_exactly(:left, :right)
        expect(and_node[:blocks][:left][:reachable]).to be_nil
        expect(children(and_node, :left).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(9)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(and_node[:blocks][:right][:reachable]).to be(true)
        expect(children(and_node, :right).size).to eq(1)

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(9)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(9)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(true_kind_node2[:kind]).to eq(true_kind)
        expect(true_kind_node2[:line]).to eql(9)
        expect(true_kind_node2[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node2)).to be_empty

        expect(read_node2[:kind]).to eq(:local_variable_read)
        expect(read_node2[:line]).to eql(10)
        expect(read_node2[:fields].compact.size).to eq(2)
        expect(read_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(read_node2[:fields].fetch(:type)).to eq(:Bool?)
        expect(populated_blocks(read_node2)).to be_empty

        expect(or_node[:kind]).to eq(:or)
        expect(or_node[:line]).to eql(11)
        expect(or_node[:fields].compact.size).to eq(1)
        expect(or_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(or_node).keys).to contain_exactly(:left, :right)
        expect(or_node[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node, :left).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(11)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(or_node[:blocks][:right][:reachable]).to be(true)
        expect(children(or_node, :right).size).to eq(1)

        expect(write_node3[:kind]).to eq(:write)
        expect(write_node3[:line]).to eql(11)
        expect(write_node3[:fields].compact).to be_empty
        expect(populated_blocks(write_node3).keys).to contain_exactly(:target, :value)
        expect(write_node3[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node3, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(11)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node3, :value).size).to eq(1)

        expect(true_kind_node3[:kind]).to eq(true_kind)
        expect(true_kind_node3[:line]).to eql(11)
        expect(true_kind_node3[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node3)).to be_empty

        expect(read_node3[:kind]).to eq(:local_variable_read)
        expect(read_node3[:line]).to eql(12)
        expect(read_node3[:fields].compact.size).to eq(2)
        expect(read_node3[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(read_node3[:fields].fetch(:type)).to eq(:Bool?)
        expect(populated_blocks(read_node3)).to be_empty

        expect(while_node[:kind]).to eq(:while)
        expect(while_node[:line]).to eql(13)
        expect(while_node[:fields].compact.size).to eq(2)
        expect(while_node[:fields].fetch(:begin_modifier)).to be(false)
        expect(while_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(while_node).keys).to contain_exactly(:predicate, :statements)
        expect(while_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(while_node, :predicate).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(13)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(while_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(while_node, :statements).size).to eq(1)

        expect(write_node4[:kind]).to eq(:write)
        expect(write_node4[:line]).to eql(14)
        expect(write_node4[:fields].compact).to be_empty
        expect(populated_blocks(write_node4).keys).to contain_exactly(:target, :value)
        expect(write_node4[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node4, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(14)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(g_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node4, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(14)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(read_node4[:kind]).to eq(:local_variable_read)
        expect(read_node4[:line]).to eql(16)
        expect(read_node4[:fields].compact.size).to eq(2)
        expect(read_node4[:fields].fetch(:variable)).to eql(g_definition.fetch(:id))
        expect(read_node4[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(read_node4)).to be_empty

        expect(begin_node2[:kind]).to eq(:begin)
        expect(begin_node2[:line]).to eql(17)
        expect(begin_node2[:fields].compact.size).to eq(1)
        expect(begin_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(begin_node2).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node2[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node2, :statements).size).to eq(1)

        expect(write_node5[:kind]).to eq(:write)
        expect(write_node5[:line]).to eql(18)
        expect(write_node5[:fields].compact).to be_empty
        expect(populated_blocks(write_node5).keys).to contain_exactly(:target, :value)
        expect(write_node5[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node5, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(18)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(write_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node5, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(18)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node4)).to be_empty
        expect(begin_node2[:blocks][:rescue_clauses][:reachable]).to be_nil
        expect(children(begin_node2, :rescue_clauses).size).to eq(1)

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(19)
        expect(rescue_node2[:fields].compact).to be_empty
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:exceptions, :statements)
        expect(rescue_node2[:blocks][:exceptions][:reachable]).to be(false)
        expect(rescue_node2[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node2, :statements).size).to eq(0)

        expect(read_node5[:kind]).to eq(:local_variable_read)
        expect(read_node5[:line]).to eql(21)
        expect(read_node5[:fields].compact.size).to eq(2)
        expect(read_node5[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(read_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(read_node5)).to be_empty

        expect(or_node2[:kind]).to eq(:or)
        expect(or_node2[:line]).to eql(22)
        expect(or_node2[:fields].compact.size).to eq(1)
        expect(or_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(or_node2).keys).to contain_exactly(:left, :right)
        expect(or_node2[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node2, :left).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(22)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(or_node2[:blocks][:right][:reachable]).to be(true)
        expect(children(or_node2, :right).size).to eq(1)

        expect(write_node6[:kind]).to eq(:write)
        expect(write_node6[:line]).to eql(22)
        expect(write_node6[:fields].compact).to be_empty
        expect(populated_blocks(write_node6).keys).to contain_exactly(:target, :value)
        expect(write_node6[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node6, :target).size).to eq(1)

        expect(local_variable_target_node7[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node7[:line]).to eql(22)
        expect(local_variable_target_node7[:fields].compact.size).to eq(1)
        expect(local_variable_target_node7[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node7)).to be_empty
        expect(write_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node6, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(22)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(foo_call[:kind]).to eq(:call)
        expect(foo_call[:line]).to eql(23)
        expect(foo_call[:fields].compact.size).to eq(5)
        expect(foo_call[:fields].fetch(:failure_class)).to eq(:NoMethodError)
        expect(foo_call[:fields].fetch(:name)).to eq(:foo)
        expect(foo_call[:fields].fetch(:safe_navigation)).to be(true)
        expect(foo_call[:fields].fetch(:forwarding)).to be(false)
        expect(foo_call[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(foo_call).keys).to contain_exactly(:receiver, :arguments)
        expect(foo_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(foo_call, :receiver).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(23)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(foo_call[:blocks][:arguments][:reachable]).to be(true)
        expect(children(foo_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(23)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(write_node7[:kind]).to eq(:write)
        expect(write_node7[:line]).to eql(23)
        expect(write_node7[:fields].compact).to be_empty
        expect(populated_blocks(write_node7).keys).to contain_exactly(:target, :value)
        expect(write_node7[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node7, :target).size).to eq(1)

        expect(local_variable_target_node8[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node8[:line]).to eql(23)
        expect(local_variable_target_node8[:fields].compact.size).to eq(1)
        expect(local_variable_target_node8[:fields].fetch(:variable)).to eql(m_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node8)).to be_empty
        expect(write_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node7, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(23)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node6)).to be_empty

        expect(read_node6[:kind]).to eq(:local_variable_read)
        expect(read_node6[:line]).to eql(24)
        expect(read_node6[:fields].compact.size).to eq(2)
        expect(read_node6[:fields].fetch(:variable)).to eql(m_definition.fetch(:id))
        expect(read_node6[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(read_node6)).to be_empty

        expect(while_node2[:kind]).to eq(:while)
        expect(while_node2[:line]).to eql(25)
        expect(while_node2[:fields].compact.size).to eq(2)
        expect(while_node2[:fields].fetch(:begin_modifier)).to be(true)
        expect(while_node2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(while_node2).keys).to contain_exactly(:predicate, :statements)
        expect(while_node2[:blocks][:predicate][:reachable]).to be_nil
        expect(children(while_node2, :predicate).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(27)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(while_node2[:blocks][:statements][:reachable]).to be(true)
        expect(children(while_node2, :statements).size).to eq(1)

        expect(write_node8[:kind]).to eq(:write)
        expect(write_node8[:line]).to eql(26)
        expect(write_node8[:fields].compact).to be_empty
        expect(populated_blocks(write_node8).keys).to contain_exactly(:target, :value)
        expect(write_node8[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node8, :target).size).to eq(1)

        expect(local_variable_target_node9[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node9[:line]).to eql(26)
        expect(local_variable_target_node9[:fields].compact.size).to eq(1)
        expect(local_variable_target_node9[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node9)).to be_empty
        expect(write_node8[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node8, :value).size).to eq(1)

        expect(integer_node7[:kind]).to eq(:integer)
        expect(integer_node7[:line]).to eql(26)
        expect(integer_node7[:fields].compact.size).to eq(1)
        expect(integer_node7[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node7)).to be_empty

        expect(read_node7[:kind]).to eq(:local_variable_read)
        expect(read_node7[:line]).to eql(28)
        expect(read_node7[:fields].compact.size).to eq(2)
        expect(read_node7[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(read_node7[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(read_node7)).to be_empty
      end
    end

    context "with locals a rescue clause writes and then reads in a block and in a lambda" do
      let(:source) { <<~RUBY }
        #{prelude}def run = yield
        begin
          1
        rescue
          a = 1
          run { a }
          b = 1
          -> { b }
        end
      RUBY

      let(:run_method) { statements.fetch(2) }
      let(:run_method_scope) { children(run_method, :body).fetch(0) }
      let(:return_value) { children(run_method_scope, :variables).fetch(1) }
      let(:return_value2) { children(run_method_scope, :variables).fetch(2) }
      let(:begin_node) { statements.fetch(3) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:run_call) { children(rescue_node, :statements).fetch(1) }
      let(:block_node) { children(run_call, :block).fetch(0) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value3) { children(block_scope, :variables).fetch(0) }
      let(:b_definition) { variable_definitions.fetch(2) }
      let(:lambda_node) { children(rescue_node, :statements).fetch(3) }
      let(:lambda_scope) { children(lambda_node, :body).fetch(0) }
      let(:return_value4) { children(lambda_scope, :variables).fetch(0) }
      let(:write_a) { children(rescue_node, :statements).fetch(0) }
      let(:write_b) { children(rescue_node, :statements).fetch(2) }
      let(:parameter_node) { children(run_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(run_method_scope, :variables).fetch(0) }
      let(:yield_node) { children(run_method_scope, :body).fetch(0) }
      let(:integer_node) { children(begin_node, :statements).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:integer_node2) { children(write_a, :value).fetch(0) }
      let(:local_variable_read_node) { children(block_scope, :body).fetch(0) }
      let(:local_variable_target_node2) { children(write_b, :target).fetch(0) }
      let(:integer_node3) { children(write_b, :value).fetch(0) }
      let(:local_variable_read_node2) { children(lambda_scope, :body).fetch(0) }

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
        expect(statements.drop(2).size).to eq(2)

        expect(run_method[:kind]).to eq(:method_definition)
        expect(run_method[:line]).to eql(5)
        expect(run_method[:fields].compact.size).to eq(4)
        expect(run_method[:fields].fetch(:name)).to eq(:run)
        expect(run_method[:fields].fetch(:kind)).to eq(:def)
        expect(run_method[:fields].fetch(:forwarding)).to be(false)
        expect(run_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(run_method).keys).to contain_exactly(:block_parameter, :body)
        expect(run_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(run_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(run_method[:blocks][:body][:reachable]).to be_nil
        expect(children(run_method, :body).size).to eq(1)

        expect(run_method_scope[:kind]).to eq(:scope)
        expect(run_method_scope[:line]).to eql(5)
        expect(run_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(run_method_scope).keys).to contain_exactly(:variables, :body)
        expect(run_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(run_method_scope, :variables).size).to eq(3)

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

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:"Proc[() -> Int32]")
        expect(populated_blocks(return_value2)).to be_empty
        expect(run_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(run_method_scope, :body).size).to eq(1)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(5)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value2.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(yield_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(yield_node)).to be_empty

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(6)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(7)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(children(begin_node, :rescue_clauses).size).to eq(1)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(8)
        expect(rescue_node[:fields].compact).to be_empty
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(false)
        expect(rescue_node[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node, :statements).size).to eq(4)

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
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(9)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(run_call[:kind]).to eq(:call)
        expect(run_call[:line]).to eql(10)
        expect(run_call[:fields].compact.size).to eq(6)
        expect(run_call[:fields].fetch(:name)).to eq(:run)
        expect(run_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(run_call[:fields].fetch(:forwarding)).to be(false)
        expect(run_call[:fields].fetch(:attribute_write)).to be(false)
        expect(run_call[:fields].fetch(:callee)).to eql(run_method.fetch(:id))
        expect(run_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(run_call).keys).to contain_exactly(:block)
        expect(run_call[:blocks][:block][:reachable]).to be_nil
        expect(children(run_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(10)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(:body)
        expect(block_node[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(10)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(1)

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(10)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(11)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(11)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_b[:blocks][:value][:reachable]).to be_nil
        expect(children(write_b, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(11)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(lambda_node[:kind]).to eq(:lambda)
        expect(lambda_node[:line]).to eql(12)
        expect(lambda_node[:fields].compact.size).to eq(1)
        expect(lambda_node[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(lambda_node).keys).to contain_exactly(:body)
        expect(lambda_node[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_node, :body).size).to eq(1)

        expect(lambda_scope[:kind]).to eq(:scope)
        expect(lambda_scope[:line]).to eql(12)
        expect(lambda_scope[:fields].compact).to be_empty
        expect(populated_blocks(lambda_scope).keys).to contain_exactly(:variables, :body)
        expect(lambda_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(lambda_scope, :variables).size).to eq(1)

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value4)).to be_empty
        expect(lambda_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(lambda_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(12)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
      end
    end

    context "with locals used up by side-by-side rescue clauses, by an inner clause and by an outer and an inner one" do
      let(:source) { <<~RUBY }
        begin
          1
        rescue A
          a = 1
          a
        rescue B
          a = 2
          a
        end
        begin
          1
        rescue
          b = 1
          begin
            2
          rescue
            d = 1
            d
            b = 2
          end
          b
        end
      RUBY

      let(:begin_node) { statements.fetch(0) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:a_definition) { children(rescue_node, :variables).fetch(0) }
      let(:rescue_node2) { children(begin_node, :rescue_clauses).fetch(1) }
      let(:a_definition2) { children(rescue_node2, :variables).fetch(0) }
      let(:begin_node2) { statements.fetch(1) }
      let(:rescue_node3) { children(begin_node2, :rescue_clauses).fetch(0) }
      let(:b_definition) { children(rescue_node3, :variables).fetch(0) }
      let(:begin_node3) { children(rescue_node3, :statements).fetch(1) }
      let(:rescue_node4) { children(begin_node3, :rescue_clauses).fetch(0) }
      let(:d_definition) { children(rescue_node4, :variables).fetch(0) }
      let(:write_b) { children(rescue_node3, :statements).fetch(0) }
      let(:read_node) { children(rescue_node3, :statements).fetch(2) }
      let(:integer_node) { children(begin_node, :statements).fetch(0) }
      let(:constant_read_node) { children(rescue_node, :exceptions).fetch(0) }
      let(:write_node) { children(rescue_node, :statements).fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:integer_node2) { children(write_node, :value).fetch(0) }
      let(:local_variable_read_node) { children(rescue_node, :statements).fetch(1) }
      let(:constant_read_node2) { children(rescue_node2, :exceptions).fetch(0) }
      let(:write_node2) { children(rescue_node2, :statements).fetch(0) }
      let(:local_variable_target_node2) { children(write_node2, :target).fetch(0) }
      let(:integer_node3) { children(write_node2, :value).fetch(0) }
      let(:local_variable_read_node2) { children(rescue_node2, :statements).fetch(1) }
      let(:integer_node4) { children(begin_node2, :statements).fetch(0) }
      let(:local_variable_target_node3) { children(write_b, :target).fetch(0) }
      let(:integer_node5) { children(write_b, :value).fetch(0) }
      let(:integer_node6) { children(begin_node3, :statements).fetch(0) }
      let(:write_node3) { children(rescue_node4, :statements).fetch(0) }
      let(:local_variable_target_node4) { children(write_node3, :target).fetch(0) }
      let(:integer_node7) { children(write_node3, :value).fetch(0) }
      let(:local_variable_read_node3) { children(rescue_node4, :statements).fetch(1) }
      let(:write_node4) { children(rescue_node4, :statements).fetch(2) }
      let(:local_variable_target_node5) { children(write_node4, :target).fetch(0) }
      let(:integer_node8) { children(write_node4, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(2)

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(1)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(children(begin_node, :rescue_clauses).size).to eq(2)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(3)
        expect(rescue_node[:fields].compact).to be_empty
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(false)
        expect(children(rescue_node, :exceptions).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(3)
        expect(constant_read_node[:fields].compact.size).to eq(3)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node[:fields].fetch(:owners)).to be_empty
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(rescue_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node, :variables).size).to eq(1)

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node, :statements).size).to eq(2)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(4)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(4)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(4)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(5)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(6)
        expect(rescue_node2[:fields].compact).to be_empty
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node2[:blocks][:exceptions][:reachable]).to be(false)
        expect(children(rescue_node2, :exceptions).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(6)
        expect(constant_read_node2[:fields].compact.size).to eq(3)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node2[:fields].fetch(:owners)).to be_empty
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(rescue_node2[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node2, :variables).size).to eq(1)

        expect(a_definition2[:kind]).to eq(:variable_definition)
        expect(a_definition2[:line]).to be_nil
        expect(a_definition2[:fields].compact.size).to eq(2)
        expect(a_definition2[:fields].fetch(:name)).to eq(:a)
        expect(a_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition2)).to be_empty
        expect(rescue_node2[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node2, :statements).size).to eq(2)

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(7)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(7)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(7)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(8)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(a_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(begin_node2[:kind]).to eq(:begin)
        expect(begin_node2[:line]).to eql(10)
        expect(begin_node2[:fields].compact.size).to eq(1)
        expect(begin_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(begin_node2).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node2[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node2, :statements).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(11)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node4)).to be_empty
        expect(children(begin_node2, :rescue_clauses).size).to eq(1)

        expect(rescue_node3[:kind]).to eq(:rescue)
        expect(rescue_node3[:line]).to eql(12)
        expect(rescue_node3[:fields].compact).to be_empty
        expect(populated_blocks(rescue_node3).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node3[:blocks][:exceptions][:reachable]).to be(false)
        expect(rescue_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node3, :variables).size).to eq(1)

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(b_definition)).to be_empty
        expect(rescue_node3[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node3, :statements).size).to eq(3)

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(13)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(13)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_b[:blocks][:value][:reachable]).to be_nil
        expect(children(write_b, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(13)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(begin_node3[:kind]).to eq(:begin)
        expect(begin_node3[:line]).to eql(14)
        expect(begin_node3[:fields].compact.size).to eq(1)
        expect(begin_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(begin_node3).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node3[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node3, :statements).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(15)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node6)).to be_empty
        expect(children(begin_node3, :rescue_clauses).size).to eq(1)

        expect(rescue_node4[:kind]).to eq(:rescue)
        expect(rescue_node4[:line]).to eql(16)
        expect(rescue_node4[:fields].compact).to be_empty
        expect(populated_blocks(rescue_node4).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node4[:blocks][:exceptions][:reachable]).to be(false)
        expect(rescue_node4[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node4, :variables).size).to eq(1)

        expect(d_definition[:kind]).to eq(:variable_definition)
        expect(d_definition[:line]).to be_nil
        expect(d_definition[:fields].compact.size).to eq(2)
        expect(d_definition[:fields].fetch(:name)).to eq(:d)
        expect(d_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(d_definition)).to be_empty
        expect(rescue_node4[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node4, :statements).size).to eq(3)

        expect(write_node3[:kind]).to eq(:write)
        expect(write_node3[:line]).to eql(17)
        expect(write_node3[:fields].compact).to be_empty
        expect(populated_blocks(write_node3).keys).to contain_exactly(:target, :value)
        expect(write_node3[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node3, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(17)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node3, :value).size).to eq(1)

        expect(integer_node7[:kind]).to eq(:integer)
        expect(integer_node7[:line]).to eql(17)
        expect(integer_node7[:fields].compact.size).to eq(1)
        expect(integer_node7[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node7)).to be_empty

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(18)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(write_node4[:kind]).to eq(:write)
        expect(write_node4[:line]).to eql(19)
        expect(write_node4[:fields].compact).to be_empty
        expect(populated_blocks(write_node4).keys).to contain_exactly(:target, :value)
        expect(write_node4[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node4, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(19)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node4, :value).size).to eq(1)

        expect(integer_node8[:kind]).to eq(:integer)
        expect(integer_node8[:line]).to eql(19)
        expect(integer_node8[:fields].compact.size).to eq(1)
        expect(integer_node8[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node8)).to be_empty

        expect(read_node[:kind]).to eq(:local_variable_read)
        expect(read_node[:line]).to eql(21)
        expect(read_node[:fields].compact.size).to eq(2)
        expect(read_node[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(read_node)).to be_empty
      end
    end

    context "with begins whose else and rescue clauses give their types and the variables at the raise" do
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
        def f = Primitive.raise_exception(E1)
        c = true
        x = nil
        r = begin
          y = 1
          if c
            f
          end
          x = 2
          "body"
        rescue E1
          x
          y
        else
          x
        end
        x
        s = begin
          f
        rescue E1
          1
        else
          2.5
        end
      RUBY

      let(:initialize_nodes) { nodes_of_kind(statements.fetch(0), :method_definition) }
      let(:initialize_scopes) { initialize_nodes.map { |node| children(node, :body).fetch(0) } }
      let(:self_types) { initialize_scopes.map { |node| children(node, :variables).fetch(0)[:fields].fetch(:type) } }
      let(:initialize_methods) { self_types.zip(initialize_nodes).to_h }
      let(:f_method) { statements.fetch(5) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:return_value) { children(f_method_scope, :variables).fetch(1) }
      let(:c_definition) { variable_definitions.fetch(1) }
      let(:x_definition) { variable_definitions.fetch(2) }
      let(:r_definition) { variable_definitions.fetch(3) }
      let(:y_definition) { variable_definitions.fetch(4) }
      let(:s_definition) { variable_definitions.fetch(5) }
      let(:exception_class) { statements.fetch(2) }
      let(:standard_error_class) { statements.fetch(3) }
      let(:e1_class) { statements.fetch(4) }
      let(:write_c) { statements.fetch(6) }
      let(:write_x) { statements.fetch(7) }
      let(:write_r) { statements.fetch(8) }
      let(:begin_node) { children(write_r, :value).fetch(0) }
      let(:write_y) { children(begin_node, :statements).fetch(0) }
      let(:conditional) { children(begin_node, :statements).fetch(1) }
      let(:write_x2) { children(begin_node, :statements).fetch(2) }
      let(:string_node) { children(begin_node, :statements).fetch(3) }
      let(:read_node) { statements.fetch(9) }
      let(:write_s) { statements.fetch(10) }
      let(:begin_node2) { children(write_s, :value).fetch(0) }
      let(:constant_read_node) { children(exception_class, :constant_path).fetch(0) }
      let(:scope_node) { children(exception_class, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node2) { children(standard_error_class, :constant_path).fetch(0) }
      let(:scope_node2) { children(standard_error_class, :body).fetch(0) }
      let(:variable_definition_node2) { children(scope_node2, :variables).fetch(0) }
      let(:constant_read_node3) { children(e1_class, :constant_path).fetch(0) }
      let(:scope_node3) { children(e1_class, :body).fetch(0) }
      let(:variable_definition_node3) { children(scope_node3, :variables).fetch(0) }
      let(:variable_definition_node4) { children(f_method_scope, :variables).fetch(0) }
      let(:raise_exception_node) { children(f_method_scope, :body).fetch(0) }
      let(:argument_node) { children(raise_exception_node, :arguments).fetch(0) }
      let(:constant_read_node4) { children(argument_node, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_c, :target).fetch(0) }
      let(:true_kind_node) { children(write_c, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_x, :target).fetch(0) }
      let(:nil_node) { children(write_x, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_r, :target).fetch(0) }
      let(:local_variable_read_node) { children(begin_node, :else_clause).fetch(0) }
      let(:local_variable_target_node4) { children(write_y, :target).fetch(0) }
      let(:integer_node) { children(write_y, :value).fetch(0) }
      let(:local_variable_read_node2) { children(conditional, :predicate).fetch(0) }
      let(:call_node) { children(conditional, :statements).fetch(0) }
      let(:local_variable_target_node5) { children(write_x2, :target).fetch(0) }
      let(:integer_node2) { children(write_x2, :value).fetch(0) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:constant_read_node5) { children(rescue_node, :exceptions).fetch(0) }
      let(:local_variable_read_node3) { children(rescue_node, :statements).fetch(0) }
      let(:local_variable_read_node4) { children(rescue_node, :statements).fetch(1) }
      let(:local_variable_target_node6) { children(write_s, :target).fetch(0) }
      let(:call_node2) { children(begin_node2, :statements).fetch(0) }
      let(:float_node) { children(begin_node2, :else_clause).fetch(0) }
      let(:rescue_node2) { children(begin_node2, :rescue_clauses).fetch(0) }
      let(:constant_read_node6) { children(rescue_node2, :exceptions).fetch(0) }
      let(:integer_node3) { children(rescue_node2, :statements).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(6)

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

        expect(r_definition[:kind]).to eq(:variable_definition)
        expect(r_definition[:line]).to be_nil
        expect(r_definition[:fields].compact.size).to eq(2)
        expect(r_definition[:fields].fetch(:name)).to eq(:r)
        expect(r_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(r_definition)).to be_empty

        expect(y_definition[:kind]).to eq(:variable_definition)
        expect(y_definition[:line]).to be_nil
        expect(y_definition[:fields].compact.size).to eq(2)
        expect(y_definition[:fields].fetch(:name)).to eq(:y)
        expect(y_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(y_definition)).to be_empty

        expect(s_definition[:kind]).to eq(:variable_definition)
        expect(s_definition[:line]).to be_nil
        expect(s_definition[:fields].compact.size).to eq(2)
        expect(s_definition[:fields].fetch(:name)).to eq(:s)
        expect(s_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(s_definition)).to be_empty
        expect(statements.drop(2).size).to eq(9)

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

        expect(f_method[:kind]).to eq(:method_definition)
        expect(f_method[:line]).to eql(12)
        expect(f_method[:fields].compact.size).to eq(4)
        expect(f_method[:fields].fetch(:name)).to eq(:f)
        expect(f_method[:fields].fetch(:kind)).to eq(:def)
        expect(f_method[:fields].fetch(:forwarding)).to be(false)
        expect(f_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(f_method).keys).to contain_exactly(:body)
        expect(children(f_method, :body).size).to eq(1)

        expect(f_method_scope[:kind]).to eq(:scope)
        expect(f_method_scope[:line]).to eql(12)
        expect(f_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method_scope).keys).to contain_exactly(:variables, :body)
        expect(f_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value)).to be_empty
        expect(f_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(f_method_scope, :body).size).to eq(1)

        expect(raise_exception_node[:kind]).to eq(:raise_exception)
        expect(raise_exception_node[:line]).to eql(12)
        expect(raise_exception_node[:fields].compact.size).to eq(3)
        expect(raise_exception_node[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node[:fields].fetch(:exception_class)).to eq(:E1)
        expect(raise_exception_node[:fields].fetch(:callee)).to eql(initialize_methods.fetch(:E1).fetch(:id))
        expect(populated_blocks(raise_exception_node).keys).to contain_exactly(:arguments)
        expect(raise_exception_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(12)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(12)
        expect(constant_read_node4[:fields].compact.size).to eq(4)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:E1)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node4[:fields].fetch(:type)).to eq(:"#<Class:E1>")
        expect(constant_read_node4[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node4)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(13)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(13)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(13)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(14)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(14)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_x[:blocks][:value][:reachable]).to be_nil
        expect(children(write_x, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(14)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(15)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(15)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_r, :value).size).to eq(1)

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(15)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:else_clause, :statements, :rescue_clauses)
        expect(begin_node[:blocks][:else_clause][:reachable]).to be(true)
        expect(children(begin_node, :else_clause).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(26)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(children(begin_node, :statements).size).to eq(4)

        expect(write_y[:kind]).to eq(:write)
        expect(write_y[:line]).to eql(16)
        expect(write_y[:fields].compact).to be_empty
        expect(populated_blocks(write_y).keys).to contain_exactly(:target, :value)
        expect(write_y[:blocks][:target][:reachable]).to be_nil
        expect(children(write_y, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(16)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_y[:blocks][:value][:reachable]).to be_nil
        expect(children(write_y, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(16)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(17)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(conditional).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(conditional[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional, :predicate).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(17)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(conditional[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional, :statements).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(18)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:f)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(f_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional, :subsequent).size).to eq(0)

        expect(write_x2[:kind]).to eq(:write)
        expect(write_x2[:line]).to eql(20)
        expect(write_x2[:fields].compact).to be_empty
        expect(populated_blocks(write_x2).keys).to contain_exactly(:target, :value)
        expect(write_x2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x2, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(20)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_x2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_x2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(20)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(string_node[:kind]).to eq(:string)
        expect(string_node[:line]).to eql(21)
        expect(string_node[:fields].compact.size).to eq(1)
        expect(string_node[:fields].fetch(:value)).to eq("body")
        expect(populated_blocks(string_node)).to be_empty
        expect(children(begin_node, :rescue_clauses).size).to eq(1)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(22)
        expect(rescue_node[:fields].compact.size).to eq(1)
        expect(rescue_node[:fields].fetch(:exception_class)).to eq(:E1)
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(true)
        expect(children(rescue_node, :exceptions).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(22)
        expect(constant_read_node5[:fields].compact.size).to eq(4)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:E1)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node5[:fields].fetch(:type)).to eq(:"#<Class:E1>")
        expect(constant_read_node5[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node5)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node, :statements).size).to eq(2)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(23)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(24)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(read_node[:kind]).to eq(:local_variable_read)
        expect(read_node[:line]).to eql(28)
        expect(read_node[:fields].compact.size).to eq(2)
        expect(read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(read_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(read_node)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(29)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(29)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(children(write_s, :value).size).to eq(1)

        expect(begin_node2[:kind]).to eq(:begin)
        expect(begin_node2[:line]).to eql(29)
        expect(begin_node2[:fields].compact.size).to eq(1)
        expect(begin_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(begin_node2).keys).to contain_exactly(:statements, :else_clause, :rescue_clauses)
        expect(begin_node2[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node2, :statements).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(30)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:f)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(f_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(call_node2)).to be_empty
        expect(begin_node2[:blocks][:else_clause][:reachable]).to be(false)
        expect(children(begin_node2, :else_clause).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(34)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node)).to be_empty
        expect(children(begin_node2, :rescue_clauses).size).to eq(1)

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(31)
        expect(rescue_node2[:fields].compact.size).to eq(1)
        expect(rescue_node2[:fields].fetch(:exception_class)).to eq(:E1)
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:exceptions, :statements)
        expect(rescue_node2[:blocks][:exceptions][:reachable]).to be(true)
        expect(children(rescue_node2, :exceptions).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(31)
        expect(constant_read_node6[:fields].compact.size).to eq(4)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:E1)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node6[:fields].fetch(:type)).to eq(:"#<Class:E1>")
        expect(constant_read_node6[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node6)).to be_empty
        expect(rescue_node2[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node2, :statements).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(32)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
      end
    end

    context "with rescue clauses that the exceptions of an earlier round reached and a later round does not" do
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
        class E3 < StandardError
        end
        def f(c)
          begin
            Primitive.raise_exception(E3) if c
            f(c)
            Primitive.raise_exception(E2)
          rescue E2, E3 => e
            e; nil
          end
          Primitive.raise_exception(E1)
        end
        f(true)
        begin
          f(true)
          Primitive.raise_exception(E2)
        rescue E2 => e
          e; nil
        end
        def g(c)
          begin
            g(c)
            Primitive.raise_exception(E2)
          rescue E2 => e
            e; nil
          end
          Primitive.raise_exception(E1)
        end
        g(true)
      RUBY

      let(:initialize_nodes) { nodes_of_kind(statements.fetch(0), :method_definition) }
      let(:initialize_scopes) { initialize_nodes.map { |node| children(node, :body).fetch(0) } }
      let(:self_types) { initialize_scopes.map { |node| children(node, :variables).fetch(0)[:fields].fetch(:type) } }
      let(:initialize_methods) { self_types.zip(initialize_nodes).to_h }
      let(:f_method) { statements.fetch(7) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:return_value) { children(f_method_scope, :variables).fetch(2) }
      let(:c_definition) { children(f_method_scope, :variables).fetch(1) }
      let(:begin_node) { children(f_method_scope, :body).fetch(0) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:e_definition) { children(rescue_node, :variables).fetch(0) }
      let(:begin_node2) { statements.fetch(9) }
      let(:rescue_node2) { children(begin_node2, :rescue_clauses).fetch(0) }
      let(:e_definition2) { children(rescue_node2, :variables).fetch(0) }
      let(:g_method) { statements.fetch(10) }
      let(:g_method_scope) { children(g_method, :body).fetch(0) }
      let(:return_value2) { children(g_method_scope, :variables).fetch(2) }
      let(:c_definition2) { children(g_method_scope, :variables).fetch(1) }
      let(:begin_node3) { children(g_method_scope, :body).fetch(0) }
      let(:rescue_node3) { children(begin_node3, :rescue_clauses).fetch(0) }
      let(:e_definition3) { children(rescue_node3, :variables).fetch(0) }
      let(:exception_class) { statements.fetch(2) }
      let(:standard_error_class) { statements.fetch(3) }
      let(:e1_class) { statements.fetch(4) }
      let(:e2_class) { statements.fetch(5) }
      let(:e3_class) { statements.fetch(6) }
      let(:conditional) { children(begin_node, :statements).fetch(0) }
      let(:f_call) { children(begin_node, :statements).fetch(1) }
      let(:raise_exception_node) { children(begin_node, :statements).fetch(2) }
      let(:raise_exception_node2) { children(f_method_scope, :body).fetch(1) }
      let(:f_call2) { statements.fetch(8) }
      let(:f_call3) { children(begin_node2, :statements).fetch(0) }
      let(:raise_exception_node3) { children(begin_node2, :statements).fetch(1) }
      let(:g_call) { children(begin_node3, :statements).fetch(0) }
      let(:raise_exception_node4) { children(begin_node3, :statements).fetch(1) }
      let(:raise_exception_node5) { children(g_method_scope, :body).fetch(1) }
      let(:g_call2) { statements.fetch(11) }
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
      let(:constant_read_node5) { children(e3_class, :constant_path).fetch(0) }
      let(:scope_node5) { children(e3_class, :body).fetch(0) }
      let(:variable_definition_node5) { children(scope_node5, :variables).fetch(0) }
      let(:parameter_node) { children(f_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node6) { children(f_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(conditional, :predicate).fetch(0) }
      let(:raise_exception_node6) { children(conditional, :statements).fetch(0) }
      let(:argument_node) { children(raise_exception_node6, :arguments).fetch(0) }
      let(:constant_read_node6) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(f_call, :arguments).fetch(0) }
      let(:local_variable_read_node2) { children(argument_node2, :value).fetch(0) }
      let(:argument_node3) { children(raise_exception_node, :arguments).fetch(0) }
      let(:constant_read_node7) { children(argument_node3, :value).fetch(0) }
      let(:constant_read_node8) { children(rescue_node, :exceptions).fetch(0) }
      let(:constant_read_node9) { children(rescue_node, :exceptions).fetch(1) }
      let(:local_variable_read_node3) { children(rescue_node, :statements).fetch(0) }
      let(:nil_node) { children(rescue_node, :statements).fetch(1) }
      let(:argument_node4) { children(raise_exception_node2, :arguments).fetch(0) }
      let(:constant_read_node10) { children(argument_node4, :value).fetch(0) }
      let(:argument_node5) { children(f_call2, :arguments).fetch(0) }
      let(:true_kind_node) { children(argument_node5, :value).fetch(0) }
      let(:constant_read_node11) { children(rescue_node2, :exceptions).fetch(0) }
      let(:local_variable_read_node4) { children(rescue_node2, :statements).fetch(0) }
      let(:nil_node2) { children(rescue_node2, :statements).fetch(1) }
      let(:argument_node6) { children(f_call3, :arguments).fetch(0) }
      let(:true_kind_node2) { children(argument_node6, :value).fetch(0) }
      let(:argument_node7) { children(raise_exception_node3, :arguments).fetch(0) }
      let(:constant_read_node12) { children(argument_node7, :value).fetch(0) }
      let(:parameter_node2) { children(g_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node7) { children(g_method_scope, :variables).fetch(0) }
      let(:constant_read_node13) { children(rescue_node3, :exceptions).fetch(0) }
      let(:local_variable_read_node5) { children(rescue_node3, :statements).fetch(0) }
      let(:nil_node3) { children(rescue_node3, :statements).fetch(1) }
      let(:argument_node8) { children(g_call, :arguments).fetch(0) }
      let(:local_variable_read_node6) { children(argument_node8, :value).fetch(0) }
      let(:argument_node9) { children(raise_exception_node4, :arguments).fetch(0) }
      let(:constant_read_node14) { children(argument_node9, :value).fetch(0) }
      let(:argument_node10) { children(raise_exception_node5, :arguments).fetch(0) }
      let(:constant_read_node15) { children(argument_node10, :value).fetch(0) }
      let(:argument_node11) { children(g_call2, :arguments).fetch(0) }
      let(:true_kind_node3) { children(argument_node11, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.drop(2).size).to eq(10)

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

        expect(e3_class[:kind]).to eq(:class)
        expect(e3_class[:line]).to eql(14)
        expect(e3_class[:fields].compact.size).to eq(2)
        expect(e3_class[:fields].fetch(:type)).to eq(:nil)
        expect(e3_class[:fields].fetch(:ancestors)).to eq(%i[E3 StandardError Exception Object BasicObject])
        expect(populated_blocks(e3_class).keys).to contain_exactly(:constant_path, :body)
        expect(e3_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(e3_class, :constant_path).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(14)
        expect(constant_read_node5[:fields].compact.size).to eq(2)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:E3)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node5)).to be_empty
        expect(e3_class[:blocks][:body][:reachable]).to be_nil
        expect(children(e3_class, :body).size).to eq(1)

        expect(scope_node5[:kind]).to eq(:scope)
        expect(scope_node5[:line]).to eql(14)
        expect(scope_node5[:fields].compact).to be_empty
        expect(populated_blocks(scope_node5).keys).to contain_exactly(:variables)
        expect(scope_node5[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node5, :variables).size).to eq(1)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"#<Class:E3>")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(f_method[:kind]).to eq(:method_definition)
        expect(f_method[:line]).to eql(16)
        expect(f_method[:fields].compact.size).to eq(4)
        expect(f_method[:fields].fetch(:name)).to eq(:f)
        expect(f_method[:fields].fetch(:kind)).to eq(:def)
        expect(f_method[:fields].fetch(:forwarding)).to be(false)
        expect(f_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(f_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(f_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(f_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(16)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(children(f_method, :body).size).to eq(1)

        expect(f_method_scope[:kind]).to eq(:scope)
        expect(f_method_scope[:line]).to eql(16)
        expect(f_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method_scope).keys).to contain_exactly(:variables, :body)
        expect(f_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(c_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value)).to be_empty
        expect(children(f_method_scope, :body).size).to eq(2)

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(17)
        expect(begin_node[:fields].compact.size).to eq(1)
        expect(begin_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(children(begin_node, :statements).size).to eq(3)

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(18)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(conditional).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(conditional[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(18)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(conditional[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional, :statements).size).to eq(1)

        expect(raise_exception_node6[:kind]).to eq(:raise_exception)
        expect(raise_exception_node6[:line]).to eql(18)
        expect(raise_exception_node6[:fields].compact.size).to eq(3)
        expect(raise_exception_node6[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node6[:fields].fetch(:exception_class)).to eq(:E3)
        expect(raise_exception_node6[:fields].fetch(:callee)).to eql(initialize_methods.fetch(:E3).fetch(:id))
        expect(populated_blocks(raise_exception_node6).keys).to contain_exactly(:arguments)
        expect(raise_exception_node6[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node6, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(18)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(18)
        expect(constant_read_node6[:fields].compact.size).to eq(4)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:E3)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node6[:fields].fetch(:type)).to eq(:"#<Class:E3>")
        expect(constant_read_node6[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node6)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional, :subsequent).size).to eq(0)

        expect(f_call[:kind]).to eq(:call)
        expect(f_call[:line]).to eql(19)
        expect(f_call[:fields].compact.size).to eq(6)
        expect(f_call[:fields].fetch(:name)).to eq(:f)
        expect(f_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(f_call[:fields].fetch(:forwarding)).to be(false)
        expect(f_call[:fields].fetch(:attribute_write)).to be(false)
        expect(f_call[:fields].fetch(:callee)).to eql(f_method.fetch(:id))
        expect(f_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(f_call).keys).to contain_exactly(:arguments)
        expect(f_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(f_call, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(19)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(19)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(raise_exception_node[:kind]).to eq(:raise_exception)
        expect(raise_exception_node[:line]).to eql(20)
        expect(raise_exception_node[:fields].compact.size).to eq(3)
        expect(raise_exception_node[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node[:fields].fetch(:exception_class)).to eq(:E2)
        expect(raise_exception_node[:fields].fetch(:callee)).to eql(initialize_methods.fetch(:E2).fetch(:id))
        expect(populated_blocks(raise_exception_node).keys).to contain_exactly(:arguments)
        expect(raise_exception_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(20)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(constant_read_node7[:kind]).to eq(:constant_read)
        expect(constant_read_node7[:line]).to eql(20)
        expect(constant_read_node7[:fields].compact.size).to eq(4)
        expect(constant_read_node7[:fields].fetch(:name)).to eq(:E2)
        expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node7[:fields].fetch(:type)).to eq(:"#<Class:E2>")
        expect(constant_read_node7[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node7)).to be_empty
        expect(children(begin_node, :rescue_clauses).size).to eq(1)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(21)
        expect(rescue_node[:fields].compact.size).to eq(2)
        expect(rescue_node[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(rescue_node[:fields].fetch(:exception_class)).to eq(:E3)
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node[:blocks][:exceptions][:reachable]).to be(true)
        expect(children(rescue_node, :exceptions).size).to eq(2)

        expect(constant_read_node8[:kind]).to eq(:constant_read)
        expect(constant_read_node8[:line]).to eql(21)
        expect(constant_read_node8[:fields].compact.size).to eq(4)
        expect(constant_read_node8[:fields].fetch(:name)).to eq(:E2)
        expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node8[:fields].fetch(:type)).to eq(:"#<Class:E2>")
        expect(constant_read_node8[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node8)).to be_empty

        expect(constant_read_node9[:kind]).to eq(:constant_read)
        expect(constant_read_node9[:line]).to eql(21)
        expect(constant_read_node9[:fields].compact.size).to eq(4)
        expect(constant_read_node9[:fields].fetch(:name)).to eq(:E3)
        expect(constant_read_node9[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node9[:fields].fetch(:type)).to eq(:"#<Class:E3>")
        expect(constant_read_node9[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node9)).to be_empty
        expect(rescue_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node, :variables).size).to eq(1)

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:E3)
        expect(populated_blocks(e_definition)).to be_empty
        expect(rescue_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(rescue_node, :statements).size).to eq(2)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(22)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:E3)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(22)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(raise_exception_node2[:kind]).to eq(:raise_exception)
        expect(raise_exception_node2[:line]).to eql(24)
        expect(raise_exception_node2[:fields].compact.size).to eq(3)
        expect(raise_exception_node2[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node2[:fields].fetch(:exception_class)).to eq(:E1)
        expect(raise_exception_node2[:fields].fetch(:callee)).to eql(initialize_methods.fetch(:E1).fetch(:id))
        expect(populated_blocks(raise_exception_node2).keys).to contain_exactly(:arguments)
        expect(raise_exception_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node2, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(24)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(constant_read_node10[:kind]).to eq(:constant_read)
        expect(constant_read_node10[:line]).to eql(24)
        expect(constant_read_node10[:fields].compact.size).to eq(4)
        expect(constant_read_node10[:fields].fetch(:name)).to eq(:E1)
        expect(constant_read_node10[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node10[:fields].fetch(:type)).to eq(:"#<Class:E1>")
        expect(constant_read_node10[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node10)).to be_empty

        expect(f_call2[:kind]).to eq(:call)
        expect(f_call2[:line]).to eql(26)
        expect(f_call2[:fields].compact.size).to eq(6)
        expect(f_call2[:fields].fetch(:name)).to eq(:f)
        expect(f_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(f_call2[:fields].fetch(:forwarding)).to be(false)
        expect(f_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(f_call2[:fields].fetch(:callee)).to eql(f_method.fetch(:id))
        expect(f_call2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(f_call2).keys).to contain_exactly(:arguments)
        expect(f_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(f_call2, :arguments).size).to eq(1)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(26)
        expect(argument_node5[:fields].compact.size).to eq(1)
        expect(argument_node5[:fields].fetch(:parameter)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(26)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(begin_node2[:kind]).to eq(:begin)
        expect(begin_node2[:line]).to eql(27)
        expect(begin_node2[:fields].compact.size).to eq(1)
        expect(begin_node2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(begin_node2).keys).to contain_exactly(:rescue_clauses, :statements)
        expect(begin_node2[:blocks][:rescue_clauses][:reachable]).to be_nil
        expect(children(begin_node2, :rescue_clauses).size).to eq(1)

        expect(rescue_node2[:kind]).to eq(:rescue)
        expect(rescue_node2[:line]).to eql(30)
        expect(rescue_node2[:fields].compact.size).to eq(1)
        expect(rescue_node2[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(populated_blocks(rescue_node2).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node2[:blocks][:exceptions][:reachable]).to be(true)
        expect(children(rescue_node2, :exceptions).size).to eq(1)

        expect(constant_read_node11[:kind]).to eq(:constant_read)
        expect(constant_read_node11[:line]).to eql(30)
        expect(constant_read_node11[:fields].compact.size).to eq(4)
        expect(constant_read_node11[:fields].fetch(:name)).to eq(:E2)
        expect(constant_read_node11[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node11[:fields].fetch(:type)).to eq(:"#<Class:E2>")
        expect(constant_read_node11[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node11)).to be_empty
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

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(31)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(e_definition2.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(31)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty
        expect(children(begin_node2, :statements).size).to eq(2)

        expect(f_call3[:kind]).to eq(:call)
        expect(f_call3[:line]).to eql(28)
        expect(f_call3[:fields].compact.size).to eq(6)
        expect(f_call3[:fields].fetch(:name)).to eq(:f)
        expect(f_call3[:fields].fetch(:safe_navigation)).to be(false)
        expect(f_call3[:fields].fetch(:forwarding)).to be(false)
        expect(f_call3[:fields].fetch(:attribute_write)).to be(false)
        expect(f_call3[:fields].fetch(:callee)).to eql(f_method.fetch(:id))
        expect(f_call3[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(f_call3).keys).to contain_exactly(:arguments)
        expect(f_call3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(f_call3, :arguments).size).to eq(1)

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(28)
        expect(argument_node6[:fields].compact.size).to eq(1)
        expect(argument_node6[:fields].fetch(:parameter)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(true_kind_node2[:kind]).to eq(true_kind)
        expect(true_kind_node2[:line]).to eql(28)
        expect(true_kind_node2[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node2)).to be_empty

        expect(raise_exception_node3[:kind]).to eq(:raise_exception)
        expect(raise_exception_node3[:line]).to eql(29)
        expect(raise_exception_node3[:fields].compact.size).to eq(3)
        expect(raise_exception_node3[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node3[:fields].fetch(:exception_class)).to eq(:E2)
        expect(raise_exception_node3[:fields].fetch(:callee)).to eql(initialize_methods.fetch(:E2).fetch(:id))
        expect(populated_blocks(raise_exception_node3).keys).to contain_exactly(:arguments)
        expect(raise_exception_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node3, :arguments).size).to eq(1)

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(29)
        expect(argument_node7[:fields].compact).to be_empty
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(constant_read_node12[:kind]).to eq(:constant_read)
        expect(constant_read_node12[:line]).to eql(29)
        expect(constant_read_node12[:fields].compact.size).to eq(4)
        expect(constant_read_node12[:fields].fetch(:name)).to eq(:E2)
        expect(constant_read_node12[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node12[:fields].fetch(:type)).to eq(:"#<Class:E2>")
        expect(constant_read_node12[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node12)).to be_empty

        expect(g_method[:kind]).to eq(:method_definition)
        expect(g_method[:line]).to eql(33)
        expect(g_method[:fields].compact.size).to eq(4)
        expect(g_method[:fields].fetch(:name)).to eq(:g)
        expect(g_method[:fields].fetch(:kind)).to eq(:def)
        expect(g_method[:fields].fetch(:forwarding)).to be(false)
        expect(g_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(g_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(g_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(g_method, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(33)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(c_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(children(g_method, :body).size).to eq(1)

        expect(g_method_scope[:kind]).to eq(:scope)
        expect(g_method_scope[:line]).to eql(33)
        expect(g_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(g_method_scope).keys).to contain_exactly(:variables, :body)
        expect(g_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(g_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(c_definition2[:kind]).to eq(:variable_definition)
        expect(c_definition2[:line]).to be_nil
        expect(c_definition2[:fields].compact.size).to eq(2)
        expect(c_definition2[:fields].fetch(:name)).to eq(:c)
        expect(c_definition2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(c_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(return_value2)).to be_empty
        expect(children(g_method_scope, :body).size).to eq(2)

        expect(begin_node3[:kind]).to eq(:begin)
        expect(begin_node3[:line]).to eql(34)
        expect(begin_node3[:fields].compact.size).to eq(1)
        expect(begin_node3[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(begin_node3).keys).to contain_exactly(:rescue_clauses, :statements)
        expect(begin_node3[:blocks][:rescue_clauses][:reachable]).to be_nil
        expect(children(begin_node3, :rescue_clauses).size).to eq(1)

        expect(rescue_node3[:kind]).to eq(:rescue)
        expect(rescue_node3[:line]).to eql(37)
        expect(rescue_node3[:fields].compact.size).to eq(1)
        expect(rescue_node3[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(populated_blocks(rescue_node3).keys).to contain_exactly(:exceptions, :variables, :statements)
        expect(rescue_node3[:blocks][:exceptions][:reachable]).to be(true)
        expect(children(rescue_node3, :exceptions).size).to eq(1)

        expect(constant_read_node13[:kind]).to eq(:constant_read)
        expect(constant_read_node13[:line]).to eql(37)
        expect(constant_read_node13[:fields].compact.size).to eq(4)
        expect(constant_read_node13[:fields].fetch(:name)).to eq(:E2)
        expect(constant_read_node13[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node13[:fields].fetch(:type)).to eq(:"#<Class:E2>")
        expect(constant_read_node13[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node13)).to be_empty
        expect(rescue_node3[:blocks][:variables][:reachable]).to be_nil
        expect(children(rescue_node3, :variables).size).to eq(1)

        expect(e_definition3[:kind]).to eq(:variable_definition)
        expect(e_definition3[:line]).to be_nil
        expect(e_definition3[:fields].compact.size).to eq(2)
        expect(e_definition3[:fields].fetch(:name)).to eq(:e)
        expect(e_definition3[:fields].fetch(:type)).to eq(:E2?)
        expect(populated_blocks(e_definition3)).to be_empty
        expect(rescue_node3[:blocks][:statements][:reachable]).to be(false)
        expect(children(rescue_node3, :statements).size).to eq(2)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(38)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(e_definition3.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node5)).to be_empty

        expect(nil_node3[:kind]).to eq(:nil)
        expect(nil_node3[:line]).to eql(38)
        expect(nil_node3[:fields].compact).to be_empty
        expect(populated_blocks(nil_node3)).to be_empty
        expect(children(begin_node3, :statements).size).to eq(2)

        expect(g_call[:kind]).to eq(:call)
        expect(g_call[:line]).to eql(35)
        expect(g_call[:fields].compact.size).to eq(6)
        expect(g_call[:fields].fetch(:name)).to eq(:g)
        expect(g_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(g_call[:fields].fetch(:forwarding)).to be(false)
        expect(g_call[:fields].fetch(:attribute_write)).to be(false)
        expect(g_call[:fields].fetch(:callee)).to eql(g_method.fetch(:id))
        expect(g_call[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(g_call).keys).to contain_exactly(:arguments)
        expect(g_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(g_call, :arguments).size).to eq(1)

        expect(argument_node8[:kind]).to eq(:argument)
        expect(argument_node8[:line]).to eql(35)
        expect(argument_node8[:fields].compact.size).to eq(1)
        expect(argument_node8[:fields].fetch(:parameter)).to eql(c_definition2.fetch(:id))
        expect(populated_blocks(argument_node8).keys).to contain_exactly(:value)
        expect(argument_node8[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node8, :value).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(35)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(c_definition2.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node6)).to be_empty

        expect(raise_exception_node4[:kind]).to eq(:raise_exception)
        expect(raise_exception_node4[:line]).to eql(36)
        expect(raise_exception_node4[:fields].compact.size).to eq(3)
        expect(raise_exception_node4[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node4[:fields].fetch(:exception_class)).to eq(:E2)
        expect(raise_exception_node4[:fields].fetch(:callee)).to eql(initialize_methods.fetch(:E2).fetch(:id))
        expect(populated_blocks(raise_exception_node4).keys).to contain_exactly(:arguments)
        expect(raise_exception_node4[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node4, :arguments).size).to eq(1)

        expect(argument_node9[:kind]).to eq(:argument)
        expect(argument_node9[:line]).to eql(36)
        expect(argument_node9[:fields].compact).to be_empty
        expect(populated_blocks(argument_node9).keys).to contain_exactly(:value)
        expect(argument_node9[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node9, :value).size).to eq(1)

        expect(constant_read_node14[:kind]).to eq(:constant_read)
        expect(constant_read_node14[:line]).to eql(36)
        expect(constant_read_node14[:fields].compact.size).to eq(4)
        expect(constant_read_node14[:fields].fetch(:name)).to eq(:E2)
        expect(constant_read_node14[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node14[:fields].fetch(:type)).to eq(:"#<Class:E2>")
        expect(constant_read_node14[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node14)).to be_empty

        expect(raise_exception_node5[:kind]).to eq(:raise_exception)
        expect(raise_exception_node5[:line]).to eql(40)
        expect(raise_exception_node5[:fields].compact.size).to eq(3)
        expect(raise_exception_node5[:fields].fetch(:forwarding)).to be(false)
        expect(raise_exception_node5[:fields].fetch(:exception_class)).to eq(:E1)
        expect(raise_exception_node5[:fields].fetch(:callee)).to eql(initialize_methods.fetch(:E1).fetch(:id))
        expect(populated_blocks(raise_exception_node5).keys).to contain_exactly(:arguments)
        expect(raise_exception_node5[:blocks][:arguments][:reachable]).to be_nil
        expect(children(raise_exception_node5, :arguments).size).to eq(1)

        expect(argument_node10[:kind]).to eq(:argument)
        expect(argument_node10[:line]).to eql(40)
        expect(argument_node10[:fields].compact).to be_empty
        expect(populated_blocks(argument_node10).keys).to contain_exactly(:value)
        expect(argument_node10[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node10, :value).size).to eq(1)

        expect(constant_read_node15[:kind]).to eq(:constant_read)
        expect(constant_read_node15[:line]).to eql(40)
        expect(constant_read_node15[:fields].compact.size).to eq(4)
        expect(constant_read_node15[:fields].fetch(:name)).to eq(:E1)
        expect(constant_read_node15[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node15[:fields].fetch(:type)).to eq(:"#<Class:E1>")
        expect(constant_read_node15[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node15)).to be_empty

        expect(g_call2[:kind]).to eq(:call)
        expect(g_call2[:line]).to eql(42)
        expect(g_call2[:fields].compact.size).to eq(6)
        expect(g_call2[:fields].fetch(:name)).to eq(:g)
        expect(g_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(g_call2[:fields].fetch(:forwarding)).to be(false)
        expect(g_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(g_call2[:fields].fetch(:callee)).to eql(g_method.fetch(:id))
        expect(g_call2[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(g_call2).keys).to contain_exactly(:arguments)
        expect(g_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(g_call2, :arguments).size).to eq(1)

        expect(argument_node11[:kind]).to eq(:argument)
        expect(argument_node11[:line]).to eql(42)
        expect(argument_node11[:fields].compact.size).to eq(1)
        expect(argument_node11[:fields].fetch(:parameter)).to eql(c_definition2.fetch(:id))
        expect(populated_blocks(argument_node11).keys).to contain_exactly(:value)
        expect(argument_node11[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node11, :value).size).to eq(1)

        expect(true_kind_node3[:kind]).to eq(true_kind)
        expect(true_kind_node3[:line]).to eql(42)
        expect(true_kind_node3[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node3)).to be_empty
      end
    end

    context "with begins that end normally, through a rescue clause, through an else and never" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize(message = nil) = nil
        end
        class StandardError < Exception
        end
        class Boom < StandardError
        end
        def raise(...) = Primitive.raise_exception(...)
        c = true
        begin
          c ? raise(Boom) : 1
        rescue Boom
          nil
        end
        begin
          1
        rescue Boom
          nil
        else
          2.5
        end
        def ended
          begin
            raise Boom
          ensure
            1
          end
        end
        begin
          ended
        rescue Boom
          true
        end
      RUBY

      let(:begin_types) { nodes_of_kind(tree, :begin).map { it[:fields].fetch(:type) } }

      it { expect(begin_types).to match(%i[Int32? Float never Bool]) }
    end

    context "with rescue clauses before and after the one that catches the exception and without an exception" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class Foo < Exception
        end
        class Bar < Exception
        end
        begin
          Primitive.raise_exception(Foo)
        rescue Bar
          1
        rescue Foo
          2
        rescue Nope
          3
        end
        begin
          4
        rescue Foo
          5
        end
      RUBY

      let(:exceptions) { nodes_of_kind(tree, :rescue).map { it[:blocks].fetch(:exceptions) } }

      it { expect(exceptions.map { it[:reachable] }).to eq([true, true, false, false]) }
    end
  end
end
