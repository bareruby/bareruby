# frozen_string_literal: true

RSpec.describe BareRuby::Compiler::ASTIR::BareRubyAST::Loader do
  let(:ast) { BareRuby::Compiler::ASTIR::BareRubyAST }

  describe "#root" do
    subject(:root) { described_class.new(text).root }

    context "with a call that has a name, a true field and a false field" do
      let(:text) { <<~YAML }
        ---
        node: {kind: call, fields: {name: m, safe_navigation: false, forwarding: true, attribute_write: false}}
      YAML

      it { is_expected.to be_a(ast::CallNode) }
      it { expect(root.name).to eq(:m) }
      it { expect(root.safe_navigation).to be(false) }
      it { expect(root.forwarding).to be(true) }
      it { expect(root.callee).to be_nil }
      it { expect(root.type).to be_nil }
    end

    context "with a method definition without a function" do
      let(:text) { <<~YAML }
        ---
        node: {kind: method_definition, fields: {name: m, kind: def, forwarding: false}}
      YAML

      it { expect(root.function).to be_nil }
    end

    context "with an integer literal" do
      let(:text) { <<~YAML }
        ---
        node: {kind: integer, fields: {value: 1}}
      YAML

      it { expect(root.value).to eq(1) }
    end

    context "with a string literal that consists of digits" do
      let(:text) { <<~YAML }
        ---
        node: {kind: string, fields: {value: {string: '1'}}}
      YAML

      it { expect(root.value).to eq("1") }
    end

    context "with a string literal that has characters outside ASCII" do
      let(:text) { <<~YAML }
        ---
        node: {kind: string, fields: {value: {string: é}}}
      YAML

      it { expect(root.value.bytes).to eq([0xC3, 0xA9]) }
    end

    context "with a string literal in Base64" do
      let(:text) { <<~YAML }
        ---
        node: {kind: string, fields: {value: {string: !binary "/wA="}}}
      YAML

      it { expect(root.value.bytes).to eq([0xFF, 0x00]) }
    end

    context "with a variable whose type is nil" do
      let(:text) { <<~YAML }
        ---
        node: {kind: variable_definition, fields: {name: a, type: nil}}
      YAML

      it { expect(root.type).to eq(:nil) }
    end

    context "with the ancestors of a class" do
      let(:text) { <<~YAML }
        ---
        node: {kind: class, fields: {ancestors: [Object, BasicObject]}}
      YAML

      it { expect(root.ancestors).to match(%i[Object BasicObject]) }
    end

    context "with a path that consists of names and a number" do
      let(:text) { <<~YAML }
        ---
        node: {kind: region_holder, fields: {path: ["@items", 0]}}
      YAML

      it { expect(root.path).to match([:@items, 0]) }
    end

    context "with a read before the scope that defines its variable" do
      let(:text) { <<~YAML }
        ---
        node: {kind: statements}
        body:
        - node: {kind: local_variable_read, fields: {variable: {ref: 1}}}
        - node: {kind: scope}
          variables:
          - node: {kind: variable_definition, fields: {name: a}}
          - node: {kind: variable_definition, id: 1, fields: {name: b}}
      YAML

      it { expect(root.body.after.variable).to equal(root.body.last.variables.last) }
    end

    context "with an environment that refers to two variables" do
      let(:text) { <<~YAML }
        ---
        node: {kind: scope}
        variables:
        - node: {kind: variable_definition, id: 1, fields: {name: a}}
        - node: {kind: variable_definition, id: 2, fields: {name: b}}
        body:
        - node: {kind: environment, fields: {variables: [{ref: 2}, {ref: 1}], regions: []}}
      YAML

      it { expect(root.body.after.variables).to match([equal(root.variables.last), equal(root.variables.after)]) }
    end

    context "with a node that has a line" do
      let(:text) { <<~YAML }
        ---
        node: {kind: nil, line: 7}
      YAML

      let(:other_members) { %i[path start_offset end_offset start_column end_line end_column] }

      it { expect(root.span.start_line).to eq(7) }
      it { expect(root.span.to_h.slice(*other_members).values).to all(be_nil) }
    end

    context "with a node that has no line" do
      let(:text) { <<~YAML }
        ---
        node: {kind: nil}
      YAML

      it { expect(root.span).to be_nil }
    end

    context "with a begin that has an empty else clause" do
      let(:text) { <<~YAML }
        ---
        node: {kind: begin}
        else_clause: []
      YAML

      it { expect(root.else_clause).to be_empty }
    end

    context "with a begin that has no else clause" do
      let(:text) { <<~YAML }
        ---
        node: {kind: begin}
      YAML

      it { expect(root.else_clause).to be_nil }
    end

    context "with an if whose statements begin with the entry of their terminal node" do
      let(:text) { <<~YAML }
        ---
        node: {kind: if}
        statements:
        - node: {kind: sub_code_block_terminal, fields: {reachable: false}}
        - node: {kind: nil}
      YAML

      it { expect(root.statements.reachable).to be(false) }
      it { expect(root.statements.map(&:class)).to match([ast::NilNode]) }
    end

    context "with a write that has a target and a value" do
      let(:text) { <<~YAML }
        ---
        node: {kind: write}
        target:
        - node: {kind: instance_variable_target, fields: {name: "@a"}}
        value:
        - node: {kind: nil}
      YAML

      let(:target) { root.target.after }
      let(:value) { root.value.after }

      it { expect(target.parent).to equal(root) }
      it { expect(target.sub_code_block_name).to eq(:target) }
      it { expect(value.parent).to equal(root) }
      it { expect(value.sub_code_block_name).to eq(:value) }
      it { expect(root.parent).to be_nil }
    end

    context "with a scope whose body has two statements" do
      let(:text) { <<~YAML }
        ---
        node: {kind: scope}
        body:
        - node: {kind: nil}
        - node: {kind: "true"}
      YAML

      it { expect(root.body.map(&:class)).to match([ast::NilNode, ast::TrueNode]) }
      it { expect(root.body.last.before).to equal(root.body.after) }
    end
  end
end
