# frozen_string_literal: true

require "tmpdir"
require "yaml"

RSpec.describe BareRuby::Compiler::ASTIR::BareRubyAST::Dumper do
  let(:ast) { BareRuby::Compiler::ASTIR::BareRubyAST }
  let(:coordinates) { { start_offset: 0, end_offset: 1, start_line: 1, end_line: 1, start_column: 0, end_column: 1 } }
  let(:span) { ast::Span.new(path: "main.rb", **coordinates) }

  def with_children(node, **sub_code_blocks)
    sub_code_blocks.each { |name, children| children.each { node.sub_code_blocks.fetch(name).insert_before(it) } }
    node
  end

  describe "#dump" do
    subject { described_class.new(root).dump }

    context "with a program whose types InferTypes decided" do
      around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

      before { File.write("main.rb", "a = 2_147_483_647\n") }

      let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
      let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
      let(:root) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result.root }

      let(:expected_text) { <<~YAML }
        ---
        node: {kind: root}
        programs:
        - node: {kind: program, line: 1, fields: {path: {string: main.rb}}}
          scope:
          - node: {kind: scope, line: 1}
            variables:
            - node: {kind: variable_definition, fields: {name: self, type: Object}}
            - node: {kind: variable_definition, id: 1, fields: {name: a, type: Int32}}
            body:
            - node: {kind: write, line: 1}
              target:
              - node: {kind: local_variable_target, line: 1, fields: {variable: {ref: 1}}}
              value:
              - node: {kind: integer, line: 1, fields: {value: 2147483647}}
      YAML

      it { is_expected.to eq(expected_text) }
    end

    context "with a scope that defines variables" do
      let(:a) { ast::VariableDefinitionNode.new(span:, name: :a) }
      let(:b) { ast::VariableDefinitionNode.new(span:, name: :b) }
      let(:c) { ast::VariableDefinitionNode.new(span:, name: :c) }
      let(:scope) { with_children(ast::ScopeNode.new(span:), variables: [a, b, c], body: statements) }

      context "when the body reads two of them in the reverse order of their definitions" do
        let(:root) { scope }
        let(:statements) { [c, a].map { ast::LocalVariableReadNode.new(span:, variable: it) } }

        let(:expected_text) { <<~YAML }
          ---
          node: {kind: scope, line: 1}
          variables:
          - node: {kind: variable_definition, id: 1, line: 1, fields: {name: a}}
          - node: {kind: variable_definition, line: 1, fields: {name: b}}
          - node: {kind: variable_definition, id: 2, line: 1, fields: {name: c}}
          body:
          - node: {kind: local_variable_read, line: 1, fields: {variable: {ref: 2}}}
          - node: {kind: local_variable_read, line: 1, fields: {variable: {ref: 1}}}
        YAML

        it { is_expected.to eq(expected_text) }
      end

      context "when a statement before the scope reads one of them" do
        let(:root) { with_children(ast::StatementsNode.new(span:), body: [read, scope]) }
        let(:read) { ast::LocalVariableReadNode.new(span:, variable: b) }
        let(:statements) { [] }

        let(:expected_text) { <<~YAML }
          ---
          node: {kind: statements, line: 1}
          body:
          - node: {kind: local_variable_read, line: 1, fields: {variable: {ref: 1}}}
          - node: {kind: scope, line: 1}
            variables:
            - node: {kind: variable_definition, line: 1, fields: {name: a}}
            - node: {kind: variable_definition, id: 1, line: 1, fields: {name: b}}
            - node: {kind: variable_definition, line: 1, fields: {name: c}}
        YAML

        it { is_expected.to eq(expected_text) }
      end

      context "when an environment refers to two of them" do
        let(:root) { scope }
        let(:statements) { [ast::EnvironmentNode.new(span:, variables: [a, c])] }

        let(:expected_text) { <<~YAML }
          ---
          node: {kind: scope, line: 1}
          variables:
          - node: {kind: variable_definition, id: 1, line: 1, fields: {name: a}}
          - node: {kind: variable_definition, line: 1, fields: {name: b}}
          - node: {kind: variable_definition, id: 2, line: 1, fields: {name: c}}
          body:
          - node: {kind: environment, line: 1, fields: {variables: [{ref: 1}, {ref: 2}], regions: []}}
        YAML

        it { is_expected.to eq(expected_text) }
      end
    end

    context "with a string longer than 80 characters" do
      let(:root) { ast::StringNode.new(span:, value: "The string stays on one line. " * 4) }

      let(:expected_text) { <<~YAML }
        ---
        node: {kind: string, line: 1, fields: {value: {string: 'The string stays on one line. The string stays on one \
        line. The string stays on one line. The string stays on one line. '}}}
      YAML

      it { is_expected.to eq(expected_text) }
    end

    context "with a string that has characters outside ASCII" do
      let(:root) { ast::StringNode.new(span:, value: "é".b.freeze) }

      let(:expected_text) { <<~YAML }
        ---
        node: {kind: string, line: 1, fields: {value: {string: é}}}
      YAML

      it { is_expected.to eq(expected_text) }
    end

    context "with a class that has ancestors" do
      let(:root) { ast::ClassNode.new(span:).tap { it.ancestors = %i[Object BasicObject] } }

      let(:expected_text) { <<~YAML }
        ---
        node: {kind: class, line: 1, fields: {ancestors: [Object, BasicObject]}}
      YAML

      it { is_expected.to eq(expected_text) }
    end

    context "with a call that has false fields and a true field" do
      let(:call_fields) { { name: :m, safe_navigation: false, forwarding: true, attribute_write: false } }
      let(:root) { ast::CallNode.new(span:, **call_fields) }

      let(:expected_text) { <<~YAML }
        ---
        node: {kind: call, line: 1, fields: {name: m, safe_navigation: false, forwarding: true, attribute_write: false}}
      YAML

      it { is_expected.to eq(expected_text) }
    end

    context "with a nil literal" do
      let(:root) { ast::NilNode.new(span:) }

      let(:expected_text) { <<~YAML }
        ---
        node: {kind: nil, line: 1}
      YAML

      it { is_expected.to eq(expected_text) }
    end

    context "with a variable whose type is nil" do
      let(:root) { ast::VariableDefinitionNode.new(span:, name: :a).tap { it.type = :nil } }

      let(:expected_text) { <<~YAML }
        ---
        node: {kind: variable_definition, line: 1, fields: {name: a, type: nil}}
      YAML

      it { is_expected.to eq(expected_text) }
    end

    context "with a begin that has an empty body" do
      let(:root) { ast::BeginNode.new(span:, else_present:) }

      context "when it has no else clause" do
        let(:else_present) { false }

        let(:expected_text) { <<~YAML }
          ---
          node: {kind: begin, line: 1}
        YAML

        it { is_expected.to eq(expected_text) }
      end

      context "when it has an empty else clause" do
        let(:else_present) { true }

        let(:expected_text) { <<~YAML }
          ---
          node: {kind: begin, line: 1}
          else_clause: []
        YAML

        it { is_expected.to eq(expected_text) }
      end
    end

    context "with a case that has an empty else clause" do
      let(:root) { ast::CaseNode.new(span:) }

      let(:expected_text) { <<~YAML }
        ---
        node: {kind: case, line: 1}
      YAML

      it { is_expected.to eq(expected_text) }
    end

    context "with an if" do
      let(:root) { with_children(ast::IfNode.new(span:), statements:) }

      context "when its empty statements are marked not reachable" do
        before { root.statements.reachable = false }

        let(:statements) { [] }

        let(:expected_text) { <<~YAML }
          ---
          node: {kind: if, line: 1}
          statements:
          - node: {kind: sub_code_block_terminal, fields: {reachable: false}}
        YAML

        it { is_expected.to eq(expected_text) }
      end

      context "when its statements are marked reachable" do
        before { root.statements.reachable = true }

        let(:statements) { [ast::NilNode.new(span:)] }

        let(:expected_text) { <<~YAML }
          ---
          node: {kind: if, line: 1}
          statements:
          - node: {kind: sub_code_block_terminal, fields: {reachable: true}}
          - node: {kind: nil, line: 1}
        YAML

        it { is_expected.to eq(expected_text) }
      end

      context "when its statements restore the position of the stack" do
        before { root.statements.restores_stack_position = true }

        let(:statements) { [ast::NilNode.new(span:)] }

        let(:expected_text) { <<~YAML }
          ---
          node: {kind: if, line: 1}
          statements:
          - node: {kind: sub_code_block_terminal, fields: {restores_stack_position: true}}
          - node: {kind: nil, line: 1}
        YAML

        it { is_expected.to eq(expected_text) }
      end

      context "when its statements keep the exception region" do
        before { root.statements.keeps_exception_region = true }

        let(:statements) { [ast::NilNode.new(span:)] }

        let(:expected_text) { <<~YAML }
          ---
          node: {kind: if, line: 1}
          statements:
          - node: {kind: sub_code_block_terminal, fields: {keeps_exception_region: true}}
          - node: {kind: nil, line: 1}
        YAML

        it { is_expected.to eq(expected_text) }
      end
    end
  end

  describe "#dump read by YAML.safe_load" do
    subject { YAML.safe_load(described_class.new(root).dump).dig("node", "fields") }

    context "with a string whose bytes are not valid UTF-8" do
      let(:root) { ast::StringNode.new(span:, value: "\xFF\x00".b.freeze) }

      it { is_expected.to eq({ "value" => { "string" => "\xFF\x00".b } }) }
    end

    context "with names that YAML would read as another value or as a symbol of its syntax" do
      let(:names) { %i[true 1 + []= #<Class:Foo> << y null] }
      let(:root) { ast::RegionHolderNode.new(span:, path: names) }

      it { is_expected.to eq({ "path" => names.map(&:name) }) }
    end
  end
end
