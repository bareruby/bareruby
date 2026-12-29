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
  end
end
